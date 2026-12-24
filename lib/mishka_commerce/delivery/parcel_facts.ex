# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.ParcelFacts do
  @moduledoc """
  A parcel as plugins, webhooks and Automation are told of it: which order it is of, how far it is and what is in it. There is no name, no address and no number
  to follow it with, as a number opens the courier's page with the address on it. A plugin that has to know more reads the parcel by its `id`.

      %{shipment: %ParcelFacts{order_number: "KC-10482", part: 1, state: :on_its_way}, from: :packed}

  Every `commerce:shipment:*` event has it as `shipment`.
  """

  use GuardedStruct

  require Ash.Query

  alias MishkaCommerce.Delivery.{Shipment, ShipmentLine}
  alias MishkaCommerce.Events
  alias MishkaCommerce.Orders.Order

  guardedstruct do
    field :id, String.t(), enforce: true
    field :order_id, String.t(), enforce: true
    field :order_number, String.t()
    field :part, integer(), enforce: true
    field :parts, integer(), doc: "In how many parcels its order goes by now."
    field :test, boolean(), default: false
    field :way, atom(), enforce: true
    field :state, atom(), enforce: true

    field :carrier, String.t(),
      doc: "The key of its courier, none for one a person wrote by name."

    field :carrier_name, String.t()
    field :service, String.t()
    field :weight_grams, integer()
    field :packed_at, DateTime.t()
    field :handed_at, DateTime.t()
    field :delivered_at, DateTime.t()
    field :expected_at, DateTime.t()
    field :seen_at, DateTime.t()

    sub_field :lines, list(struct()), structs: true, default: [] do
      field :order_line_id, String.t(), enforce: true
      field :variant_id, String.t()
      field :sku, String.t()
      field :quantity, integer(), enforce: true
    end
  end

  @same [:id, :order_id, :part, :test, :way, :state, :carrier, :carrier_name, :service] ++
          [:weight_grams, :packed_at, :handed_at, :delivered_at, :expected_at, :seen_at]
  @line [:order_line_id, :variant_id, :sku, :quantity]

  @doc "The facts of a stored parcel."
  @spec of(struct()) :: t()
  def of(%{id: id, order_id: order_id, site_id: site_id} = parcel) do
    lines =
      ShipmentLine
      |> Ash.Query.filter(shipment_id == ^id)
      |> Ash.Query.sort(position: :asc)
      |> Ash.read!(tenant: site_id, authorize?: false)

    parts =
      Shipment
      |> Ash.Query.filter(order_id == ^order_id and state != :opened)
      |> Ash.count!(tenant: site_id, authorize?: false)

    %{number: number} =
      Order
      |> Ash.Query.filter(id == ^order_id)
      |> Ash.Query.select([:number])
      |> Ash.read_one!(tenant: site_id, authorize?: false)

    {:ok, facts} =
      parcel
      |> Map.take(@same)
      |> Map.merge(%{order_number: number, parts: parts, lines: Enum.map(lines, &line/1)})
      |> Map.reject(fn {_name, value} -> is_nil(value) end)
      |> builder()

    facts
  end

  defp line(line),
    do: line |> Map.take(@line) |> Map.reject(fn {_name, value} -> is_nil(value) end)

  @doc "The news of a parcel that moved, with where it was. Nothing when it stayed."
  @spec news(struct()) :: [{String.t(), map()}]
  def news(%{__metadata__: %{parcel_moved: %{from: from}}} = parcel),
    do: [{Events.shipment_moved(), %{shipment: of(parcel), from: from}}]

  def news(_stayed), do: []

  @doc "The news of a parcel whose courier or number is another now."
  @spec changed(struct()) :: [{String.t(), map()}]
  def changed(parcel), do: [{Events.shipment_changed(), %{shipment: of(parcel)}}]

  @doc "The news that nothing was heard of a parcel for too long."
  @spec quiet(struct()) :: [{String.t(), map()}]
  def quiet(%{__metadata__: %{gone_quiet: true}} = parcel),
    do: [{Events.shipment_quiet(), %{shipment: of(parcel)}}]

  def quiet(_heard_of_again), do: []
end
