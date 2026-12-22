# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.Placed do
  @moduledoc "Puts a rate after the others of its zone (`at: :last`) or before them (`at: :first`)."

  use Ash.Resource.Change

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.ShippingRate

  @impl true
  def change(changeset, [at: at], _context) do
    Changeset.before_action(changeset, fn changeset ->
      Changeset.force_change_attribute(changeset, :position, position(at, changeset))
    end)
  end

  defp position(at, %{tenant: site_id} = changeset) do
    zone_id = Changeset.get_attribute(changeset, :zone_id)

    rates =
      ShippingRate
      |> Ash.Query.filter(zone_id == ^zone_id)
      |> Ash.Query.set_tenant(site_id)

    case at do
      :last -> (Ash.max!(rates, :position, authorize?: false) || 0) + 1
      :first -> (Ash.min!(rates, :position, authorize?: false) || 0) - 1
    end
  end
end
