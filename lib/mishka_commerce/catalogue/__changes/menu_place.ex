# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.MenuPlace do
  @moduledoc """
  Moves a collection to the place `to` among those a buyer sees in the menu, counted from 0. The rows of the menu are held
  for it and read again once they are, so two people who move at once leave one order, and each row is numbered from 1. A hidden one keeps its
  place between the others.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Catalogue.Collection
  alias MishkaCommerce.Resources.Helpers.EventLock

  @impl true
  def change(changeset, _opts, _context), do: Changeset.before_action(changeset, &moved/1)

  defp moved(%{data: %{id: id, site_id: site_id}} = changeset) do
    :ok = EventLock.wait(Collection, site_id)
    rows = menu(site_id)
    seen = rows |> Enum.reject(& &1.hidden) |> Enum.map(& &1.id)

    if id in seen do
      to = Changeset.get_argument(changeset, :to)
      order = seen |> List.delete(id) |> List.insert_at(to, id)
      places = rows |> in_their_slots(order) |> Enum.with_index(1)
      {now, place} = Enum.find(places, fn {row, _place} -> row.id == id end)
      Enum.each(places, &numbered(&1, id))
      Changeset.force_change_attribute(%{changeset | data: now}, :menu_position, place)
    else
      message = dgettext_noop("errors", "is not in the menu")
      Changeset.add_error(changeset, field: :in_menu, message: message)
    end
  end

  defp menu(site_id) do
    opts = [tenant: site_id, authorize?: false]
    menu = Ash.Query.filter(Collection, in_menu and is_nil(removed_at))
    menu |> Ash.Query.sort(:id) |> Ash.Query.lock(:for_update) |> Ash.read!(opts)
    menu |> Ash.Query.sort(menu_position: :asc, id: :asc) |> Ash.read!(opts)
  end

  defp in_their_slots(rows, order) do
    by_id = Map.new(rows, &{&1.id, &1})

    {placed, []} =
      Enum.map_reduce(rows, order, fn
        %{hidden: true} = row, order -> {row, order}
        _seen, [next | order] -> {by_id[next], order}
      end)

    placed
  end

  defp numbered({%{id: id}, _place}, id), do: :ok
  defp numbered({%{menu_position: place}, place}, _moved), do: :ok

  defp numbered({row, place}, _moved) do
    row
    |> Changeset.for_update(:system_renumber, %{menu_position: place},
      tenant: row.site_id,
      authorize?: false
    )
    |> Ash.update!()
  end
end
