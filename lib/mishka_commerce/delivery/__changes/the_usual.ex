# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.TheUsual do
  @moduledoc """
  Keeps one usual box. `way: :take` makes this box the usual one and the other one not. `way: :first` makes a box that
  comes into a store with no usual one the usual one.
  """

  use Ash.Resource.Change

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Box

  @impl true
  def change(changeset, [way: way], _context),
    do: Changeset.before_action(changeset, &usual(&1, way))

  defp usual(%{tenant: site_id, data: %{id: id}} = changeset, way) do
    others =
      Box
      |> Ash.Query.filter(usual and is_nil(removed_at) and id != ^(id || Ash.UUID.generate()))
      |> Ash.Query.lock(:for_update)
      |> Ash.read!(tenant: site_id, authorize?: false)

    case {way, others} do
      {:first, [_other | _]} ->
        changeset

      _taken ->
        Enum.each(others, &no_more/1)
        Changeset.force_change_attribute(changeset, :usual, true)
    end
  end

  defp no_more(%{site_id: site_id} = box),
    do: Ash.update!(box, %{}, action: :system_unusual, tenant: site_id, authorize?: false)
end
