# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Exporting do
  @moduledoc """
  Writes the file of an export, two hundred records at a time: they are read as the person who asked, behind the last one by its id, and
  their part of the file is kept with the place reached (`MishkaCommerce.Io.Running.through/2`). So the memory it takes does not grow
  with the list, and an export that was stopped goes on behind its last part.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.{Events, Failure, PluginRun}
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Io.Changes.Asked
  alias MishkaCommerce.Io.{Files, Formats, Running, Shown}

  @batch 200

  @doc "Writes what is still missing of the file."
  @spec go(module(), map()) :: :ok | :stopped | {:error, String.t()}
  def go(map, %{run: run, site_id: site_id} = scope) do
    case Formats.fetch(run.format, site_id) do
      {:ok, format} ->
        columns = names(run.columns, scope.columns)
        step(run, %{map: map, scope: scope, format: format, columns: columns})

      :error ->
        {:error,
         gettext("The format of the file is switched off. Switch its plugin on, then go on.")}
    end
  end

  defp names([], all), do: Enum.map(all, & &1.name)
  defp names(wanted, all), do: for(%{name: name} <- all, name in wanted, do: name)

  defp step(run, %{scope: %{site_id: site_id}} = how) do
    records = page(run, how)
    rows = records |> how.map.rows(how.scope) |> List.flatten()
    most = Asked.most_rows(site_id)

    with :ok <- few_enough(run.rows + length(rows), most),
         {:ok, rows} <- asked(rows, run),
         {:ok, text} <- text(rows, run, how, length(records) < @batch) do
      written =
        Running.through(run, fn run ->
          Files.write(run, :out, run.parts, text)
          Running.note(run, noted(run, records, rows, text, how))
        end)

      case written do
        {:ok, run} when length(records) == @batch -> step(run, how)
        {:ok, _whole} -> :ok
        :stopped -> :stopped
      end
    end
  end

  defp page(%{place: place, ids: ids, filters: filters}, %{map: map, scope: scope}) do
    map.query(scope)
    |> Shown.narrow(filters, scope.user)
    |> ticked(ids)
    |> behind(place)
    |> Ash.Query.unset([:sort, :limit, :offset])
    |> Ash.Query.sort(id: :asc)
    |> Ash.Query.limit(@batch)
    |> Ash.read!(page: false)
    |> List.wrap()
  end

  defp ticked(query, nil), do: query
  defp ticked(query, ids), do: Ash.Query.filter(query, id in ^ids)

  defp behind(query, nil), do: query
  defp behind(query, id), do: Ash.Query.filter(query, id > ^id)

  defp few_enough(rows, most) when rows <= most, do: :ok

  defp few_enough(_rows, most) do
    {:error,
     gettext(
       "These are more than {$most} rows. Narrow the list with its filters, and take it out in parts.",
       most: Localized.number(most)
     )}
  end

  defp asked([], _run), do: {:ok, []}

  defp asked(rows, %{list: list, site_id: site_id, format: format}) do
    question = %{list: list, format: format, rows: rows}

    case PluginRun.ask(Events.io_before_export(), question, site_id) do
      {:ok, %{rows: rows}} when is_list(rows) -> {:ok, rows}
      {:refuse, sentence} -> {:error, sentence}
    end
  end

  defp text(rows, %{parts: parts, rows: before}, %{format: format, columns: columns}, last?) do
    with {:ok, open} <- edge(format, :open, columns, parts == 0),
         {:ok, lines} <- lines(rows, before, format, columns),
         {:ok, close} <- edge(format, :close, columns, last?),
         do: {:ok, [open, lines, close]}
  end

  defp lines(rows, before, format, columns) do
    rows
    |> Enum.with_index(before)
    |> Enum.reduce_while([], fn {row, index}, lines ->
      cells = Enum.map(columns, &cell(row[&1]))

      case Failure.guarded(format, :row, [columns, cells, index]) do
        {:ok, line} -> {:cont, [lines, line]}
        :error -> {:halt, :error}
      end
    end)
    |> case do
      :error -> {:error, failed()}
      lines -> {:ok, lines}
    end
  end

  defp cell(nil), do: nil
  defp cell(number) when is_integer(number), do: number
  defp cell("" <> text), do: text
  defp cell(another), do: to_string(another)

  defp edge(format, edge, columns, true) do
    if function_exported?(format, edge, 1) do
      with :error <- Failure.guarded(format, edge, [columns]), do: {:error, failed()}
    else
      {:ok, ""}
    end
  end

  defp edge(_format, _edge, _columns, false), do: {:ok, ""}

  defp failed, do: gettext("The format of the file could not write a row. Take another one.")

  defp noted(run, records, rows, text, %{format: format}) do
    count = run.rows + length(rows)

    %{
      parts: run.parts + 1,
      bytes: run.bytes + IO.iodata_length(text),
      rows: count,
      read: count,
      place: place(List.last(records), run.place),
      file_name: run.file_name || file_name(run, format)
    }
  end

  defp place(nil, before), do: before
  defp place(%{id: id}, _before), do: id

  defp file_name(%{list: list, site_id: site_id}, format) do
    day = site_id |> TimeZones.today() |> Date.to_iso8601()
    "#{list}-#{day}.#{Formats.facts(format).extension}"
  end
end
