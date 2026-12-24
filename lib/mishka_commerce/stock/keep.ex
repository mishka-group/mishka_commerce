# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Keep do
  @moduledoc """
  What a `MishkaCommerce.Stock.Hold` keeps, and how it comes to keep something else. `settle/3` makes the
  hold keep exactly what is wanted, whatever it kept before: it takes what is missing and gives back what is
  too much. Everything runs in the transaction of `MishkaCommerce.Stock`, with the hold's own row locked.

  Units are taken from the Shop first, then from the other places in the order they were made. What the
  shelves do not have is sold ahead when the product says so, up to its cap, and then the whole quantity
  that is missing waits for the next units that come in.
  """

  require Ash.Query

  alias MishkaCommerce.Stock.{Hold, HoldLine, Levels, Places, Units}

  @typedoc "Where units of a variant are kept: the place, and whether they are sold ahead."
  @type place :: {String.t(), boolean()}

  @doc "Makes the hold keep what is wanted, or answers the variants there is not enough of."
  @spec settle(Hold.t(), %{String.t() => Units.wanted()}, String.t()) ::
          :ok | {:short, [String.t()]}
  def settle(hold, wanted, site_id) do
    needs = needs(hold, wanted, site_id)

    case for(need <- needs, short?(need), do: need.id) do
      [] -> take(needs, hold, site_id)
      ids -> {:short, ids}
    end
  end

  @doc "The variants there is not enough of for what is wanted, beside what the hold keeps already, if there is one. It takes nothing."
  @spec lacking(Hold.t() | nil, %{String.t() => Units.wanted()}, String.t()) :: [String.t()]
  def lacking(hold, wanted, site_id),
    do: for(need <- needs(hold, wanted, site_id), short?(need), do: need.id)

  defp needs(hold, wanted, site_id) do
    kept = if hold, do: kept(hold, site_id), else: %{}
    levels = Levels.read(Map.keys(wanted), site_id)
    ids = Enum.sort(Enum.uniq(Map.keys(wanted) ++ Map.keys(kept)))

    for id <- ids,
        {units, ahead} = want(wanted[id]),
        need = units - Enum.sum(Map.values(kept[id] || %{})),
        need != 0,
        do: %{id: id, need: need, ahead: ahead, levels: levels[id] || [], kept: kept[id] || %{}}
  end

  defp want(nil), do: {0, :no}
  defp want(%{units: units, ahead: ahead}), do: {units, ahead}

  # What a plain read says is not there is refused before anything is locked.
  defp short?(%{need: need}) when need < 0, do: false
  defp short?(%{ahead: :any}), do: false

  defp short?(%{need: need, levels: levels, ahead: ahead}) do
    Levels.free(levels) < need and not room_ahead?(ahead, levels, need)
  end

  defp room_ahead?(:no, _levels, _need), do: false
  defp room_ahead?(cap, levels, need), do: Enum.sum_by(levels, & &1.pre_ordered) + need <= cap

  defp take(needs, hold, site_id) do
    needs
    |> Enum.reduce_while([], fn need, changed ->
      case one(need, site_id) do
        :short -> {:halt, {:short, [need.id]}}
        by -> {:cont, [{need, by} | changed]}
      end
    end)
    |> case do
      {:short, ids} -> {:short, ids}
      changed -> keep(changed, hold, site_id)
    end
  end

  defp one(%{need: need} = asked, site_id) when need < 0, do: give(asked, -need, site_id)

  defp one(%{need: need, levels: levels} = asked, site_id) do
    if Levels.free(levels) >= need, do: from_shelves(asked, site_id), else: ahead(asked, site_id)
  end

  defp from_shelves(%{id: id, need: need, levels: levels}, site_id) do
    {by, left} =
      Enum.reduce_while(levels, {%{}, need}, fn level, {by, left} ->
        case hold_at(level, left, id, site_id) do
          0 -> {:cont, {by, left}}
          ^left -> {:halt, {Map.put(by, {level.location_id, false}, left), 0}}
          some -> {:cont, {Map.put(by, {level.location_id, false}, some), left - some}}
        end
      end)

    if left == 0, do: by, else: :short
  end

  # The one atomic update settles it. Who comes second at the last units looks again at what is left of the
  # place, now with its row locked, so the second answer is final. Only that row: this one may already hold a
  # later place than another it would lock, and the two would wait for each other.
  defp hold_at(level, wanted, id, site_id) do
    some = min(wanted, level.on_shelf - level.held)

    with true <- some > 0,
         :short <- Levels.shift(site_id, id, level.location_id, %{held: some}) do
      left = Levels.lock(level, site_id)
      again(min(wanted, left.on_shelf - left.held), level, id, site_id)
    else
      false -> 0
      {:ok, _level} -> some
    end
  end

  defp again(some, _level, _id, _site_id) when some <= 0, do: 0

  defp again(some, level, id, site_id) do
    {:ok, _level} = Levels.shift(site_id, id, level.location_id, %{held: some})
    some
  end

  defp ahead(%{ahead: :no}, _site_id), do: :short

  defp ahead(%{id: id, need: need, ahead: cap, levels: levels}, site_id) do
    main = Places.main(site_id).id
    if not Enum.any?(levels, &(&1.location_id == main)), do: Levels.open(site_id, id, main)

    case Levels.shift(site_id, id, main, %{pre_ordered: need}, if(cap != :any, do: cap)) do
      {:ok, _level} -> %{{main, true} => need}
      :short -> :short
    end
  end

  # What was sold ahead goes back first, then the last place first.
  defp give(%{id: id, kept: kept}, units, site_id) do
    {by, 0} =
      kept
      |> Enum.sort_by(fn {{location_id, ahead?}, _units} -> {ahead?, location_id} end, :desc)
      |> Enum.reduce({%{}, units}, fn {place, some}, {by, left} ->
        given = min(some, left)
        {if(given > 0, do: Map.put(by, place, -given), else: by), left - given}
      end)

    give_back(%{id => by}, site_id)
    by
  end

  defp give_back(by_variant, site_id) do
    for {id, by} <- Enum.sort(by_variant), {place, moved} <- levels_of(by) do
      {:ok, _level} = Levels.shift(site_id, id, place, moved)
    end

    :ok
  end

  defp levels_of(by) do
    by
    |> Enum.group_by(fn {{location_id, _ahead?}, _units} -> location_id end)
    |> Enum.sort()
    |> Enum.map(fn {location_id, some} ->
      {location_id, Map.new(some, fn {{_id, ahead?}, units} -> {counter(ahead?), units} end)}
    end)
  end

  defp counter(true), do: :pre_ordered
  defp counter(false), do: :held

  defp keep(changed, hold, site_id) do
    for {%{id: id, kept: kept}, by} <- changed, {{location_id, ahead?} = place, units} <- by do
      %{
        hold_id: hold.id,
        variant_id: id,
        location_id: location_id,
        ahead: ahead?,
        quantity: Map.get(kept, place, 0) + units
      }
    end
    |> lines(site_id)
  end

  @doc "Writes how many units the hold keeps on each of the lines."
  @spec lines([map()], String.t()) :: :ok
  def lines([], _site_id), do: :ok

  def lines(lines, site_id) do
    %{status: :success} =
      Ash.bulk_create(lines, HoldLine, :system_keep,
        tenant: site_id,
        authorize?: false,
        return_errors?: true,
        stop_on_error?: true,
        notify?: false
      )

    :ok
  end

  @doc "What the hold keeps now: by the variant, then by the place."
  @spec kept(Hold.t(), String.t()) :: %{String.t() => %{place() => pos_integer()}}
  def kept(%Hold{id: id}, site_id) do
    HoldLine
    |> Ash.Query.filter(hold_id == ^id and quantity > 0)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.group_by(& &1.variant_id, &{{&1.location_id, &1.ahead}, &1.quantity})
    |> Map.new(fn {variant_id, places} -> {variant_id, Map.new(places)} end)
  end

  @doc "Gives every unit of a hold that just ended back to its place."
  @spec give_all(Hold.t(), String.t()) :: [String.t()]
  def give_all(hold, site_id) do
    kept = kept(hold, site_id)

    kept
    |> Map.new(fn {id, places} -> {id, Map.new(places, fn {at, units} -> {at, -units} end)} end)
    |> give_back(site_id)

    HoldLine
    |> Ash.Query.filter(hold_id == ^hold.id and quantity > 0)
    |> Ash.bulk_update!(:system_empty, %{},
      strategy: :atomic,
      tenant: site_id,
      authorize?: false
    )

    Map.keys(kept)
  end
end
