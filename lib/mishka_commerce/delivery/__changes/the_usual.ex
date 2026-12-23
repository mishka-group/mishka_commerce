# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.TheUsual do
  @moduledoc """
  Keeps one usual box. `way: :take` makes this box the usual one and the other one not. `way: :first` makes a box that
  comes into a store with no usual one the usual one.

  It decides about the boxes as they are now, locked, and not as the page that asked had them.
  """

  use Ash.Resource.Change

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Box
  alias MishkaCommerce.Resources.Helpers.EventLock

  @impl true
  def change(changeset, [way: way], _context),
    do: Changeset.before_action(changeset, &usual(&1, way))

  defp usual(%{tenant: site_id, data: %{id: id} = seen} = changeset, way) do
    :ok = EventLock.wait(Box, site_id)
    {own, others} = id |> held(site_id) |> Enum.split_with(&(&1.id == id))

    case {way, others} do
      {:first, [_other | _]} ->
        changeset

      _taken ->
        Enum.each(others, &no_more/1)
        now = List.first(own, seen)
        Changeset.force_change_attribute(%{changeset | data: now}, :usual, true)
    end
  end

  defp held(nil, site_id),
    do: Box |> Ash.Query.filter(usual and is_nil(removed_at)) |> lock(site_id)

  defp held(id, site_id),
    do: Box |> Ash.Query.filter(id == ^id or (usual and is_nil(removed_at))) |> lock(site_id)

  defp lock(query, site_id),
    do: query |> Ash.Query.lock(:for_update) |> Ash.read!(tenant: site_id, authorize?: false)

  defp no_more(%{site_id: site_id} = box),
    do: Ash.update!(box, %{}, action: :system_unusual, tenant: site_id, authorize?: false)
end
