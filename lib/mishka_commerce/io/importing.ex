# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Importing do
  @moduledoc """
  Brings the rows of a file in, or only tries to.

    1. **The file is fetched** from its link or its plugin, once, and kept. Nothing is asked of that address again.
    2. **It is read through**, and nothing is written: a file that breaks off, has too many rows or lacks the column a row is found by is
       refused whole, and what its rows are called is kept, so a row may name one that comes later.
    3. **Each record is written** in a transaction of its own, with the count and the place in the file
       (`MishkaCommerce.Io.Running.through/2`). What is wrong with one is noted, and the next goes on. A record that is there already is
       compared with its row, and written only where they differ.
    4. **The records that named a later one** are given to the map again.

  A plugin is asked for each record before its transaction opens (`commerce:io:before_import`), and its pictures are fetched then too.

  A record written in the first go, but for what it named, is counted there: its number is kept below zero.

  A try does the same with the real actions and takes each transaction back, so what it says is what would happen.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.{Events, Failure, PluginRun}
  alias MishkaCommerce.Io.Changes.Asked
  alias MishkaCommerce.Io.{Files, Formats, Mapping, Pictures, Problem, Running, Sources, Wrong}

  @most_problems 1_000
  @most_of_one 1_000

  @doc "Brings in what is still missing."
  @spec go(module(), map()) :: :ok | :stopped | {:error, String.t()}
  def go(map, scope) do
    with {:ok, run} <- fetched(scope),
         {:ok, format} <- format(run),
         {:ok, run} <- read_through(run, map, format, scope) do
      how = %{map: map, format: format, scope: %{scope | run: run}}
      with {:ok, run} <- first(run, how), do: again(run, how)
    end
  end

  defp fetched(%{run: %{fetched: true} = run}), do: {:ok, run}

  defp fetched(%{run: %{source: "link", link: address, site_id: site_id} = run}) do
    with {:ok, format} <- format_of(address, site_id),
         {:ok, bytes} <- Files.bring(run, address),
         do: Running.through(run, &Running.note(&1, here(bytes, format)))
  end

  defp fetched(%{run: %{source: source, list: list, site_id: site_id} = run}) do
    with {:ok, plugin} <- Sources.fetch(source, list, site_id),
         {:ok, {:ok, format, pieces}} <- Failure.guarded(plugin, :fetch, [list, site_id]),
         {:ok, bytes} <- kept(pieces, run) do
      Running.through(run, &Running.note(&1, here(bytes, format)))
    else
      {:ok, {:error, "" <> sentence}} ->
        {:error, sentence}

      {:error, sentence} ->
        {:error, sentence}

      _off_or_failed ->
        {:error, gettext("The plugin that has the rows did not give them. Try again later.")}
    end
  end

  defp kept(pieces, run) do
    Files.keep(run, List.wrap(pieces))
  rescue
    error ->
      Failure.log("the rows of a plugin", :error, error, __STACKTRACE__)
      :error
  end

  defp here(bytes, format), do: %{bytes: bytes, source_format: format, fetched: true}

  defp format_of(address, site_id) do
    name = address |> URI.parse() |> Map.get(:path)

    case Formats.of_file(name, site_id) do
      {:ok, format} -> {:ok, format}
      :error -> {:ok, "csv"}
    end
  end

  defp format(%{source_format: key, site_id: site_id}) do
    case Formats.fetch(key, site_id) do
      {:ok, format} ->
        {:ok, format}

      :error ->
        {:error,
         gettext("The format of the file is switched off. Switch its plugin on, then go on.")}
    end
  end

  defp read_through(run, map, format, %{memo: memo, site_id: site_id} = scope) do
    most = Asked.most_rows(site_id)

    run
    |> lines(format)
    |> Enum.reduce_while({0, nil}, fn
      {_line, {:stop, sentence}}, _count ->
        {:halt, {:error, sentence}}

      _row, {^most, _heads} ->
        {:halt, {:error, too_many(most)}}

      {_line, {:wrong, _sentence}}, {count, heads} ->
        {:cont, {count + 1, heads}}

      {_line, cells}, {count, heads} ->
        name_all(map, cells, memo)
        {:cont, {count + 1, heads || Map.keys(cells)}}
    end)
    |> case do
      {:error, sentence} -> {:error, sentence}
      {0, _heads} -> {:error, gettext("The file has no rows.")}
      {_count, nil} -> {:error, gettext("No row of the file can be read.")}
      {count, heads} -> known(heads, count, run, scope)
    end
  end

  defp name_all(map, cells, memo) do
    if function_exported?(map, :names, 1),
      do: :ets.insert(memo, for(name <- map.names(cells), do: {{:named, name}, true}))
  end

  defp too_many(most) do
    gettext(
      "The file has more than {$most} rows. Split it and bring the parts in one after the other.",
      most: Localized.number(most)
    )
  end

  defp known(heads, count, %{find_by: find_by, existing: existing} = run, %{columns: columns}) do
    names = Enum.map(columns, & &1.name)

    cond do
      Enum.all?(heads, &(&1 not in names)) ->
        {:error,
         gettext(
           "The first line of the file has none of the columns of this list. Take the list out once, and use the first line of that file."
         )}

      find_by not in heads and existing == :update ->
        {:error, gettext("The file has no column “{$name}” to find the rows by.", name: find_by)}

      run.rows == count ->
        {:ok, run}

      true ->
        Running.through(run, &Running.note(&1, %{rows: count}))
    end
  end

  defp lines(run, format), do: run |> Files.stream(:in) |> format.read()

  defp records(run, %{map: map, format: format, scope: scope}) do
    run
    |> lines(format)
    |> Stream.map(fn {line, cells} -> %{line: line, cells: cells} end)
    |> Stream.chunk_while(
      nil,
      fn row, open -> joined(row, open, key(map, row, scope)) end,
      fn
        nil -> {:cont, nil}
        {_key, _count, rows} -> {:cont, Enum.reverse(rows), nil}
      end
    )
    |> Stream.with_index(1)
  end

  defp key(_map, %{cells: {:wrong, _sentence}}, _scope), do: nil

  defp key(map, %{cells: cells}, scope) do
    if function_exported?(map, :key, 2), do: map.key(cells, scope)
  end

  defp joined(row, nil, key), do: {:cont, {key, 1, [row]}}

  defp joined(row, {key, count, rows}, key) when not is_nil(key) and count < @most_of_one,
    do: {:cont, {key, count + 1, [row | rows]}}

  defp joined(row, {_another, _count, rows}, key),
    do: {:cont, Enum.reverse(rows), {key, 1, [row]}}

  defp first(%{step: :again} = run, _how), do: {:ok, run}

  defp first(%{place: place} = run, how) do
    behind = String.to_integer(place || "0")

    run
    |> records(how)
    |> Stream.drop(behind)
    |> Enum.reduce_while({:ok, run}, &one(&1, &2, how))
    |> case do
      {:ok, run} -> Running.through(run, &Running.note(&1, %{step: :again, place: nil}))
      over -> over
    end
  end

  defp again(%{later: []}, _how), do: :ok

  defp again(%{later: later, place: place} = run, how) do
    behind = String.to_integer(place || "0")
    wanted = later |> Enum.map(&abs/1) |> Enum.filter(&(&1 > behind)) |> MapSet.new()
    how = put_in(how.scope.last?, true)

    run
    |> records(how)
    |> Stream.filter(fn {_rows, number} -> number in wanted end)
    |> Enum.reduce_while({:ok, run}, &one(&1, &2, how))
    |> case do
      {:ok, _run} -> :ok
      over -> over
    end
  end

  defp one({rows, number}, {:ok, run}, how) do
    with {:ok, rows} <- readable(rows, how.scope),
         {:ok, run} <- tried(rows, number, run, how) do
      {:cont, {:ok, run}}
    else
      :stopped ->
        {:halt, :stopped}

      {:undone, became} ->
        run |> noted(rows, number, became, how) |> going_on()

      {:refused, error} ->
        wrong = Wrong.of(error, rows, Mapping.lines(how.scope))
        run |> noted(rows, number, wrong, how) |> going_on()

      {:error, _problems} = wrong ->
        run |> noted(rows, number, wrong, how) |> going_on()
    end
  end

  defp readable(rows, scope) do
    case for(%{line: line, cells: {:wrong, sentence}} <- rows, do: {line, nil, sentence}) do
      [] -> asked(rows, scope)
      problems -> {:error, problems}
    end
  end

  defp going_on({:ok, run}), do: {:cont, {:ok, run}}
  defp going_on(:stopped), do: {:halt, :stopped}

  defp tried(rows, number, run, %{map: map, scope: %{try?: try?} = scope} = how) do
    if function_exported?(map, :addresses, 2),
      do: rows |> map.addresses(scope) |> Enum.each(&Pictures.id(&1, scope))

    Mapping.keep_lines(scope, [])

    Running.through(run, fn run ->
      case written(rows, how.map, %{scope | run: run}) do
        {:error, _problems} = wrong -> {:undo, wrong}
        became when try? -> {:undo, became}
        became -> count(run, rows, number, became, how)
      end
    end)
  end

  defp noted(run, rows, number, became, how),
    do: Running.through(run, &count(&1, rows, number, became, how))

  defp count(%{step: step} = run, rows, number, became, _how) do
    read = if step == :first, do: length(rows), else: 0
    facts = %{place: to_string(number), read: run.read + read}
    Running.note(run, Map.merge(facts, counted(run, rows, number, became)))
  end

  defp counted(run, rows, _number, {:error, problems}) do
    problems |> Enum.take(max(@most_problems - run.wrong, 0)) |> Enum.each(&problem(run, &1))
    %{wrong: run.wrong + length(rows)}
  end

  defp counted(%{step: :first, later: later}, _rows, number, {_what, :later}),
    do: %{later: later ++ [number]}

  defp counted(%{step: :first, later: later} = run, rows, number, {what, {:later, :done}}),
    do: run |> more(what, rows) |> Map.put(:later, later ++ [-number])

  defp counted(%{step: :again, later: later} = run, rows, number, {what, _done}),
    do: if(-number in later, do: %{}, else: more(run, what, rows))

  defp counted(run, rows, _number, {_what, :same}), do: more(run, :same, rows)
  defp counted(run, rows, _number, {what, :done}), do: more(run, what, rows)

  defp more(run, what, rows), do: %{what => Map.fetch!(run, what) + length(rows)}

  defp problem(%{id: id, site_id: site_id}, {line, column, words}) do
    Problem
    |> Ash.Changeset.for_create(
      :system_write,
      %{run_id: id, line: line, column: column, words: String.slice(words, 0, 1_000)},
      tenant: site_id,
      authorize?: false
    )
    |> Ash.create!()
  end

  defp written(rows, map, scope) do
    with {:ok, record} <- map.find(rows, scope), do: put(rows, record, map, scope)
  rescue
    error in [DBConnection.ConnectionError, Postgrex.Error] ->
      reraise error, __STACKTRACE__

    error ->
      Failure.log("a row of an import", :error, error, __STACKTRACE__)
      [%{line: line} | _more] = rows

      {:error,
       [
         {line, nil,
          gettext("This row could not be saved, and the reason is in the log of the site.")}
       ]}
  end

  defp put(_rows, nil, _map, %{run: %{existing: :update}}), do: {:left, :done}
  defp put(_rows, %{}, _map, %{run: %{existing: :add}, last?: false}), do: {:left, :done}

  defp put(rows, record, map, scope) do
    case map.write(rows, record, scope) do
      {:ok, became} -> {if(record, do: :updated, else: :added), became}
      {:error, problems} -> {:error, problems}
    end
  end

  defp asked(rows, %{run: %{list: list, site_id: site_id, try: try?}}) do
    question = %{list: list, try?: try?, rows: Enum.map(rows, & &1.cells)}

    case PluginRun.ask(Events.io_before_import(), question, site_id) do
      {:ok, %{rows: cells}} when length(cells) == length(rows) ->
        rows = Enum.zip_with(rows, cells, &%{&1 | cells: &2})
        {:ok, rows}

      {:refuse, sentence} ->
        {:error, [{hd(rows).line, nil, sentence}]}
    end
  end
end
