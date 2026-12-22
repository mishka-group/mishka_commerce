# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Calculations.ByPlace do
  @moduledoc """
  What of a `MishkaCommerce.Stock.Shelf` is in each place of its store, the Shop first, for whoever counts one of them:

      [%{id: id, name: "Shop", free: 50, held: 2}, %{id: id, name: "Storeroom", free: 10, held: 0}]

  `free` is what lies there and no order holds. A place it never was at has none. The places and the units are read as the
  system, once for each store of the list.
  """

  use Ash.Resource.Calculation

  require Ash.Query

  alias MishkaCommerce.Stock.{Levels, Location}

  @typedoc "One place and what of the variant is there."
  @type there :: %{
          id: String.t(),
          name: String.t(),
          free: non_neg_integer(),
          held: non_neg_integer()
        }

  @impl true
  def load(_query, _opts, _context), do: [:id, :site_id]

  @impl true
  def calculate(shelves, _opts, _context) do
    there =
      shelves
      |> Enum.group_by(& &1.site_id, & &1.id)
      |> Enum.reduce(%{}, fn {site_id, ids}, there -> Map.merge(there, of_store(ids, site_id)) end)

    Enum.map(shelves, &there[&1.id])
  end

  defp of_store(ids, site_id) do
    levels = Levels.read(ids, site_id)
    places = places(site_id)

    for id <- ids, into: %{} do
      {id, Enum.map(places, &at(&1, Map.get(levels, id, [])))}
    end
  end

  defp places(site_id) do
    Location
    |> Ash.Query.filter(active)
    |> Ash.Query.sort(id: :asc)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp at(%{id: id, name: name}, levels) do
    level = Enum.find(levels, %{on_shelf: 0, held: 0}, &(&1.location_id == id))
    %{id: id, name: name, free: level.on_shelf - level.held, held: level.held}
  end
end
