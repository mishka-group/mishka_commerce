# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Maps.Parcels do
  @moduledoc """
  The parcels, one a row: the courier, what the label cost, the scans, the address and the things in it. They are only taken out: a
  parcel is packed from an order.

  Who only packs gets no postage, as on the page of a parcel. The email and the phone of the buyer are in no column.
  """

  @behaviour MishkaCommerce.Io.Mapping

  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCommerce.Io.Cells, only: [joined: 1, money: 1, plain: 1]
  import MishkaCommerce.Io.Mapping, only: [column: 2]

  alias MishkaCommerce.Delivery.Shipment

  @load [:number, :goes_to, :lines, :scans]
  @address [:name, :company, :line1, :line2, :city, :region, :postcode, :country]

  @impl true
  def key, do: "parcels"

  @impl true
  def label, do: gettext("Parcels")

  @impl true
  def permissions, do: ["admin:dashboard:commerce:delivery"]

  @impl true
  def find_by, do: []

  @impl true
  def columns(_site_id) do
    [
      column("id", gettext("Id")),
      column("order", gettext("Order number")),
      column("part", gettext("Parcel of the order")),
      column("state", gettext("State")),
      column("packed_at", gettext("Packed at")),
      column("courier", gettext("Courier")),
      column("tracking_number", gettext("Tracking number")),
      column("service", gettext("Service")),
      column("weight_grams", gettext("Weight in grams")),
      column("postage", gettext("Postage")),
      column("currency", gettext("Currency")),
      column("scans", gettext("Scans")),
      column("ship_name", gettext("Name at the address")),
      column("ship_company", gettext("Company")),
      column("ship_line1", gettext("Street and number")),
      column("ship_line2", gettext("Second line")),
      column("ship_city", gettext("City")),
      column("ship_region", gettext("State or province")),
      column("ship_postcode", gettext("Postcode")),
      column("ship_country", gettext("Country")),
      column("things", gettext("Things")),
      column("test", gettext("Test order"))
    ]
  end

  @impl true
  def query(%{opts: opts}),
    do: Shipment |> Ash.Query.for_read(:read, %{}, opts) |> Ash.Query.load(@load)

  @impl true
  def rows(parcels, _scope), do: Enum.map(parcels, &[of_parcel(&1)])

  defp of_parcel(%{goes_to: address} = parcel) do
    Map.merge(address(address), %{
      "id" => parcel.id,
      "order" => plain(parcel.number),
      "part" => parcel.part,
      "state" => plain(parcel.state),
      "packed_at" => plain(parcel.packed_at),
      "courier" => plain(parcel.carrier_name),
      "tracking_number" => plain(parcel.tracking_number),
      "service" => plain(parcel.service),
      "weight_grams" => parcel.weight_grams,
      "postage" => money(parcel.label_cost),
      "currency" => currency(parcel.label_cost),
      "scans" => joined(parcel.scans |> Enum.reverse() |> Enum.map(&scan/1)),
      "things" =>
        joined(for line <- parcel.lines, do: "#{line.sku || line.name} x #{line.quantity}"),
      "test" => plain(parcel.test)
    })
  end

  defp scan(%{at: at, kind: kind, place: place}),
    do: [plain(at), plain(kind), place] |> Enum.reject(&is_nil/1) |> Enum.join(" ")

  defp currency(%Money{currency: currency}), do: plain(currency)
  defp currency(_none_or_hidden), do: nil

  defp address(address),
    do: for(name <- @address, into: %{}, do: {"ship_#{name}", plain(address[name])})
end
