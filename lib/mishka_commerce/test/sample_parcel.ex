# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.SampleParcel do
  @moduledoc """
  A packed parcel of a store, for a test of a courier (`MishkaCommerce.Test.CarrierCase`): one piece of an order that is paid, on its way to a made-up address.
  """

  alias MishkaCommerce.Delivery.Shipment
  alias MishkaCommerce.Orders.Placing
  alias MishkaCommerce.Test.{Sales, World}

  @place %{
    name: "Mara Voss",
    line1: "214 Alder Street",
    city: "Portland",
    region: "OR",
    postcode: "97214",
    country: "US"
  }

  @doc "Packs it, with 900 grams."
  @spec of(MishkaCommerce.Test.store()) :: struct()
  def of(%{site: %{id: site_id}} = store) do
    world = %World{stores: %{sample: store}, here: :sample}
    snapshot = Sales.snapshot(world, ship_to: @place)
    {:ok, order} = Placing.by_hand(Ash.UUIDv7.generate(), snapshot, tenant: site_id)
    Sales.pay(world, order)
    given = %{order_id: order.id, weight_grams: 900}

    Shipment
    |> Ash.Changeset.for_create(:pack, given, tenant: site_id, authorize?: false)
    |> Ash.create!()
  end
end
