# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.Looked do
  @moduledoc """
  Asks the courier of a parcel for its scans, before the transaction, and hands them to `MishkaCommerce.Delivery.Tracking`. Whatever it answers, it is asked again
  later while the parcel is on the road.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.{Couriers, Quiet, Shipment, Tracking}

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.before_transaction(&asked/1)
    |> Changeset.before_action(&again/1)
  end

  defp asked(%{valid?: false} = changeset), do: changeset

  defp asked(%{data: parcel} = changeset) do
    with {:ok, scans} <- Couriers.scans(parcel), do: Tracking.write(parcel, scans)
    changeset
  end

  defp again(%{data: %{id: id, site_id: site_id}} = changeset) do
    %{state: state} = parcel = Ash.get!(Shipment, id, tenant: site_id, authorize?: false)
    on? = state in [:packed | Shipment.on_the_road()]
    look_at = if on?, do: Quiet.look_at(DateTime.utc_now(), parcel)
    Changeset.force_change_attribute(changeset, :look_at, look_at)
  end
end
