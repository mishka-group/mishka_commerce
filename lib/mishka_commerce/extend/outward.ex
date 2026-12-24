# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Outward do
  @moduledoc """
  What a store tells the outside by a webhook (`MishkaCommerce.Extend.Webhook`): each event with the notice of
  `MishkaCommerce.Events` it comes from and the record it carries.

  An event whose notice nobody tells yet has none here. It is shown as not there yet, and a webhook cannot be made for it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Events

  # {event, the record it carries, the notices it comes from}
  @events [
    {"order.placed", "order", [Events.order_placed()]},
    {"order.paid", "order", [Events.order_paid()]},
    {"order.step_changed", "order", [Events.order_step_done()]},
    {"order.shipped", "order", [Events.order_step_done()]},
    {"order.delivered", "order", [Events.order_step_done()]},
    {"order.cancelled", "order", [Events.order_changed()]},
    {"shipment.slow", "order", [Events.shipment_quiet()]},
    {"refund.created", "order", [Events.order_refunded()]},
    {"return.opened", "return", []},
    {"product.created", "product", [Events.product_created()]},
    {"product.updated", "product", [Events.product_updated(), Events.product_published()]},
    {"stock.changed", "variant", [Events.stock_moved()]},
    {"stock.low", "variant", [Events.stock_ran_low()]},
    {"cart.left", "cart", []},
    {"cart.recovered", "cart", []},
    {"customer.created", "customer", []},
    {"discount.used", "discount", []},
    {"payout.paid", "payout", []}
  ]

  @names Enum.map(@events, &elem(&1, 0))
  @told for {name, _record, [_ | _]} <- @events, do: name
  @carries Map.new(@events, fn {name, record, _notices} -> {name, record} end)
  @from Enum.reduce(@events, %{}, fn {name, _record, notices}, from ->
          Enum.reduce(notices, from, &Map.update(&2, &1, [name], fn names -> names ++ [name] end))
        end)

  @doc "Every event of the plan, in their order."
  @spec all() :: [String.t()]
  def all, do: @names

  @doc "The events that are sent now."
  @spec told() :: [String.t()]
  def told, do: @told

  @doc "Whether the event is sent now."
  @spec told?(String.t()) :: boolean()
  def told?(event), do: event in @told

  @doc "The sort of record the event carries: `\"order\"`."
  @spec carries(String.t()) :: String.t()
  def carries(event), do: Map.fetch!(@carries, event)

  @doc "The notices of `MishkaCommerce.Events` the events come from."
  @spec notices() :: [String.t()]
  def notices, do: Map.keys(@from)

  @doc "The events the outside hears of a notice: `[\"stock.changed\"]`."
  @spec heard_as(String.t()) :: [String.t()]
  def heard_as(notice), do: Map.get(@from, notice, [])

  @doc """
  What the outside is told of a notice: each event with the id of its record and what a person calls it, or nil.

      Outward.of("commerce:order:paid", %{order: %{id: "…", number: "KC-1"}})
      #=> [{"order.paid", "…", "KC-1"}]
  """
  @spec of(String.t(), map()) :: [{String.t(), String.t(), String.t() | nil}]
  def of(notice, payload) do
    for event <- Map.get(@from, notice, []),
        fits?(event, payload),
        {id, called} = record(payload),
        do: {event, id, called}
  end

  defp fits?("order.shipped", %{step: step}), do: step == "shipped"
  defp fits?("order.delivered", %{step: step}), do: step == "delivered"
  defp fits?("order.cancelled", %{order: %{state: state}}), do: state == :cancelled
  defp fits?(_event, _payload), do: true

  defp record(%{order: %{id: id, number: number}}), do: {id, number}
  defp record(%{shipment: %{order_id: id, order_number: number}}), do: {id, number}
  defp record(%{product: %{id: id}}), do: {id, nil}
  defp record(%{move: %{variant_id: id}}), do: {id, nil}
  defp record(%{variant_id: id}), do: {id, nil}

  @doc "When the event is sent, in the reader's words."
  @spec label(String.t()) :: String.t()
  def label("order.placed"), do: gettext("An order is placed")
  def label("order.paid"), do: gettext("The money arrived")
  def label("order.step_changed"), do: gettext("An order reached a step")
  def label("order.shipped"), do: gettext("The courier took the parcel")
  def label("order.delivered"), do: gettext("The buyer has it")
  def label("order.cancelled"), do: gettext("An order was cancelled")
  def label("shipment.slow"), do: gettext("Nothing was heard of a parcel for days")
  def label("refund.created"), do: gettext("Money went back to a buyer")
  def label("return.opened"), do: gettext("A buyer asked to send something back")
  def label("product.created"), do: gettext("A product was added")
  def label("product.updated"), do: gettext("A product was changed")
  def label("stock.changed"), do: gettext("The stock of a variant changed")
  def label("stock.low"), do: gettext("A variant runs low")
  def label("cart.left"), do: gettext("A cart was left")
  def label("cart.recovered"), do: gettext("A cart that was left became an order")
  def label("customer.created"), do: gettext("A new buyer")
  def label("discount.used"), do: gettext("A code was used")
  def label("payout.paid"), do: gettext("Money reached the bank")
end
