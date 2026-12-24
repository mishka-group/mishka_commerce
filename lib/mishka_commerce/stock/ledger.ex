# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Ledger do
  @moduledoc """
  Everything that changes what is on a shelf goes through here: the level moves and its line is written,
  in one transaction, so the number shown is always the sum of its moves (`MishkaCommerce.Stock.Check`).
  Only what comes in opens a level, so nothing is written for a variant that never was at the place.
  Each function runs in the transaction of its caller and answers with the moves it wrote, or with a
  sentence, which rolls the caller back.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Stock.{Levels, Places, StockLevel, StockMove}

  @times 40

  @typedoc "A change at one place. `by` moves what is held or sold ahead with it."
  @type entry :: %{
          required(:variant_id) => String.t(),
          required(:location_id) => String.t(),
          required(:kind) => atom(),
          required(:quantity) => integer(),
          optional(:by) => Levels.by(),
          optional(atom()) => term()
        }

  @typedoc "Who did it and why, on each line that is written."
  @type facts :: %{optional(atom()) => term()}

  @doc "Moves the level of each entry and writes its line. The entries are locked in one order whatever order they come in."
  @spec write([entry()], facts(), String.t()) :: {:ok, [StockMove.t()]} | {:short, String.t()}
  def write(entries, facts, site_id) do
    entries
    |> Enum.sort_by(&{&1.variant_id, &1.location_id})
    |> Enum.reduce_while([], fn entry, moves ->
      case one(entry, facts, site_id) do
        :short -> {:halt, {:short, entry.variant_id}}
        nil -> {:cont, moves}
        move -> {:cont, [move | moves]}
      end
    end)
    |> case do
      {:short, variant_id} -> {:short, variant_id}
      moves -> {:ok, Enum.reverse(moves)}
    end
  end

  defp one(%{variant_id: variant_id, location_id: location_id} = entry, facts, site_id) do
    by = Map.put(entry[:by] || %{}, :on_shelf, entry.quantity)

    case shift(site_id, variant_id, location_id, by) do
      {:ok, level} -> line(entry, level, facts, site_id)
      :short -> :short
    end
  end

  defp shift(site_id, variant_id, location_id, by) do
    with :short <- Levels.shift(site_id, variant_id, location_id, by),
         true <- by.on_shelf > 0 and not level?(site_id, variant_id, location_id) do
      Levels.open(site_id, variant_id, location_id)
      Levels.shift(site_id, variant_id, location_id, by)
    else
      {:ok, level} -> {:ok, level}
      false -> :short
    end
  end

  defp level?(site_id, variant_id, location_id) do
    StockLevel
    |> Ash.Query.filter(variant_id == ^variant_id and location_id == ^location_id)
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  defp line(%{quantity: 0}, _level, _facts, _site_id), do: nil

  defp line(%{quantity: quantity} = entry, level, facts, site_id) do
    given =
      facts
      |> Map.merge(Map.delete(entry, :by))
      |> Map.merge(%{before: level.on_shelf - quantity, after: level.on_shelf})

    StockMove
    |> Ash.Changeset.for_create(:system_write, given, tenant: site_id, authorize?: false)
    |> Ash.create!()
  end

  @doc """
  Changes how many units of a variant can be sold: `:add` some, `:take` some away, or `:set` the number that
  was counted. What comes goes to the Shop, or to `location_id`; what goes is taken from the Shop first. A count that
  names a `location_id` is of that place alone, and one that names none is of every place together. What a
  buyer holds stays. `seen` is the number the person counted from, of that place when they counted one: when it is another
  by now, nothing is written.
  """
  @spec change(String.t(), map(), facts(), String.t()) ::
          {:ok, [StockMove.t()]} | {:error, atom(), String.t()}
  def change(variant_id, %{way: way, units: units} = asked, facts, site_id) do
    levels = [variant_id] |> Levels.read(site_id, true) |> Map.get(variant_id, [])
    free = counted(way, levels, asked[:location_id])
    shelf = Enum.sum_by(levels, & &1.on_shelf)

    with :ok <- unseen(asked[:seen], free),
         :ok <- place(asked[:location_id], site_id),
         {:ok, by} <- by(way, units, free, shelf),
         :ok <- fits(shelf + by),
         :ok <- there(levels, asked[:location_id], by) do
      levels
      |> spread(by, asked[:location_id], site_id)
      |> Enum.map(fn {place, some} ->
        %{variant_id: variant_id, location_id: place, kind: asked.kind, quantity: some}
      end)
      |> write(facts, site_id)
      |> case do
        {:ok, moves} -> {:ok, moves}
        {:short, _variant_id} -> {:error, :units, gettext("This place does not hold that many.")}
      end
    end
  end

  defp place(id, site_id) do
    if Places.of_store?(id, site_id),
      do: :ok,
      else: {:error, :location_id, gettext("This is no place of the store.")}
  end

  defp unseen(nil, _free), do: :ok
  defp unseen(seen, free) when seen == free or (seen == 0 and free < 0), do: :ok

  defp unseen(_seen, free) do
    {:error, :units,
     gettext("Some were sold or moved meanwhile: it is {$units} now. Count it again.",
       units: max(free, 0)
     )}
  end

  defp counted(:set, levels, place) when is_binary(place), do: free_at(levels, place)
  defp counted(_way, levels, _place), do: Levels.free(levels)

  defp by(:add, units, _free, _shelf) when units > 0, do: {:ok, units}
  defp by(:take, units, free, _shelf) when units > 0 and units <= free, do: {:ok, -units}

  defp by(:take, units, free, shelf) when units > 0,
    do: {:error, :units, too_many(max(free, 0), shelf - max(free, 0))}

  defp by(:set, units, free, _shelf) when units == free or (units == 0 and free < 0),
    do: {:error, :units, gettext("That is the number it has.")}

  defp by(:set, units, free, _shelf), do: {:ok, units - free}
  defp by(_way, _none, _free, _shelf), do: {:error, :units, gettext("Write at least 1.")}

  defp too_many(0, 0), do: gettext("Nothing is on the shelf, so nothing can go.")

  defp too_many(0, _held),
    do: gettext("Open orders hold all that is on the shelf, so nothing can go.")

  defp too_many(free, 0),
    do: gettext("Only {$units} on the shelf, so no more can go.", units: free)

  defp too_many(free, held) do
    gettext("Only {$units} can go: open orders hold {$held} more.", units: free, held: held)
  end

  defp there(levels, place, by) when is_binary(place) and by < 0,
    do: levels |> free_at(place) |> holds(-by)

  defp there(_levels, _place, _by), do: :ok

  defp free_at(levels, place),
    do: Enum.find_value(levels, 0, &(&1.location_id == place && &1.on_shelf - &1.held))

  defp fits(units) do
    if units <= Levels.most(),
      do: :ok,
      else: {:error, :units, gettext("A variant holds 99,999 units at most.")}
  end

  defp spread(_levels, by, place, site_id) when by > 0,
    do: [{place || Places.main(site_id).id, by}]

  defp spread(_levels, by, place, _site_id) when is_binary(place), do: [{place, by}]

  defp spread(levels, by, nil, _site_id) do
    {places, _left} =
      Enum.flat_map_reduce(levels, -by, fn level, left ->
        case min(level.on_shelf - level.held, left) do
          0 -> {[], left}
          some -> {[{level.location_id, -some}], left - some}
        end
      end)

    places
  end

  @doc "Moves units of a variant between two places. What can be sold stays the same."
  @spec move(String.t(), map(), facts(), String.t()) ::
          {:ok, [StockMove.t()]} | {:error, atom(), String.t()}
  def move(_variant_id, %{from_id: place, to_id: place}, _facts, _site_id),
    do: {:error, :to_id, gettext("Pick another place than the one they are in.")}

  def move(variant_id, %{from_id: from, to_id: to, units: units}, facts, site_id) do
    levels = [variant_id] |> Levels.read(site_id, true) |> Map.get(variant_id, [])

    out = %{variant_id: variant_id, location_id: from, kind: :moved_out, quantity: -units}
    into = %{variant_id: variant_id, location_id: to, kind: :moved_in, quantity: units}

    with :ok <- levels |> free_at(from) |> holds(units),
         :ok <- place(to, site_id),
         do: write([out, into], facts, site_id)
  end

  defp holds(there, units) when units <= there, do: :ok

  defp holds(there, _units),
    do: {:error, :units, gettext("This place holds {$units} of it that can go.", units: there)}

  @doc """
  Writes the opposite of every move of the group, once. Refused when units it would take are sold or held by
  now, and for a group that was undone.
  """
  @spec undo(String.t(), facts(), String.t()) ::
          {:ok, [StockMove.t()]} | {:error, atom(), String.t()}
  def undo(group_id, facts, site_id) do
    moves =
      StockMove
      |> Ash.Query.filter(group_id == ^group_id)
      |> Ash.Query.sort(variant_id: :asc, location_id: :asc)
      |> Ash.Query.lock(:for_update)
      |> Ash.read!(tenant: site_id, authorize?: false)

    if undone?(group_id, site_id) do
      {:error, :base, gettext("This was undone already.")}
    else
      moves
      |> Enum.map(&opposite/1)
      |> write(Map.merge(facts, %{undoes_id: group_id}), site_id)
      |> case do
        {:ok, undone} ->
          {:ok, undone}

        {:short, _variant_id} ->
          {:error, :base,
           gettext("Some of these units are sold or held by now, so this can't be undone.")}
      end
    end
  end

  @doc """
  `undo/3` of what a person did by hand. What an order, a parcel, a return, a batch or the doctor wrote is
  undone where it was made, and an undo is not undone.
  """
  @spec undo_by_hand(String.t(), facts(), String.t()) ::
          {:ok, [StockMove.t()]} | {:error, atom(), String.t()}
  def undo_by_hand(group_id, facts, site_id) do
    others? =
      StockMove
      |> Ash.Query.filter(group_id == ^group_id)
      |> Ash.Query.filter(
        not is_nil(source_type) or not is_nil(undoes_id) or
          kind not in ^StockMove.by_a_person()
      )
      |> Ash.exists?(tenant: site_id, authorize?: false)

    if others?,
      do: {:error, :base, gettext("This is undone where it was made.")},
      else: undo(group_id, facts, site_id)
  end

  @doc "Whether the group was undone."
  @spec undone?(String.t(), String.t()) :: boolean()
  def undone?(group_id, site_id) do
    StockMove
    |> Ash.Query.filter(undoes_id == ^group_id)
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  defp opposite(move) do
    %{
      variant_id: move.variant_id,
      location_id: move.location_id,
      quantity: -move.quantity,
      kind: other(move.kind)
    }
  end

  defp other(:moved_out), do: :moved_in
  defp other(:moved_in), do: :moved_out
  defp other(_by_hand), do: :correction

  @doc """
  The moves a source wrote and nobody undid, so a job that runs again finds them. A source that was undone may write anew, under its id and which time it is
  (`next/2`), at most #{@times} times.
  """
  @spec of_source({String.t(), String.t()}, String.t()) :: [StockMove.t()]
  def of_source({type, id}, site_id) do
    StockMove
    |> Ash.Query.filter(source_type == ^type and source_id in ^each_time(id) and not undone)
    |> Ash.Query.sort(variant_id: :asc, location_id: :asc)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  @doc "The source as its next moves are written under, one that no move has yet."
  @spec next({String.t(), String.t()}, String.t()) :: {String.t(), String.t()}
  def next({type, id}, site_id) do
    used =
      StockMove
      |> Ash.Query.filter(source_type == ^type and source_id in ^each_time(id))
      |> Ash.Query.select([:source_id])
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> MapSet.new(& &1.source_id)

    unused = id |> each_time() |> Enum.find(id, &(&1 not in used))
    {type, unused}
  end

  defp each_time(id), do: [id | Enum.map(2..@times, &"#{id}:#{&1}")]
end
