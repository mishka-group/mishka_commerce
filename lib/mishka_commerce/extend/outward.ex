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
    {"return.opened", "return", [Events.return_asked()]},
    {"product.created", "product", [Events.product_created()]},
    {"product.updated", "product", [Events.product_updated(), Events.product_published()]},
    {"stock.changed", "variant", [Events.stock_moved()]},
    {"stock.low", "variant", [Events.stock_ran_low()]},
    {"cart.left", "cart", [Events.cart_left()]},
    {"cart.recovered", "cart", [Events.cart_recovered()]},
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

  @typedoc "One event of a notice."
  @type told :: %{
          event: String.t(),
          record_id: String.t(),
          called: String.t() | nil,
          facts: %{String.t() => String.t() | integer()}
        }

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
  What the outside is told of a notice: each event with the id of its record, what a person calls it, and what was so at that moment.
  A payload that names no record, as a plugin or a test may tell one, is nothing the outside hears.

      Outward.of("commerce:order:paid", %{order: %{id: "…", number: "KC-1", state: :open, …}})
      #=> [%{event: "order.paid", record_id: "…", called: "KC-1", facts: %{"state" => "open", …}}]
  """
  @spec of(String.t(), map()) :: [told()]
  def of(notice, payload) do
    case record(payload) do
      nil ->
        []

      {id, called, facts} ->
        for event <- heard_as(notice),
            fits?(event, payload),
            do: %{event: event, record_id: id, called: called, facts: plain(facts)}
    end
  end

  defp fits?("order.shipped", payload), do: :shipped in reached(payload)
  defp fits?("order.delivered", payload), do: :delivered in reached(payload)
  defp fits?("order.cancelled", payload), do: match?(%{order: %{state: :ended}}, payload)
  defp fits?(_event, _payload), do: true

  defp reached(payload), do: Map.get(payload, :reached, [])

  defp record(%{order: %{id: "" <> id} = order} = payload) do
    now = Map.take(order, [:step, :state, :payment_state])
    {id, Map.get(order, :number), Map.merge(now, Map.take(payload, [:step, :from]))}
  end

  defp record(%{shipment: %{id: shipment_id, order_id: "" <> id} = shipment}) do
    facts = shipment |> Map.take([:part, :state]) |> Map.put(:shipment_id, shipment_id)
    {id, Map.get(shipment, :order_number), facts}
  end

  defp record(%{return: %{id: "" <> id} = return}),
    do: {id, nil, Map.take(return, [:order_id, :state, :reason, :wants, :way_back])}

  defp record(%{cart: %{id: "" <> id} = cart}),
    do: {id, nil, Map.take(cart, [:stage, :units])}

  defp record(%{product: %{id: "" <> id} = product}), do: {id, nil, Map.take(product, [:status])}

  defp record(%{move: %{variant_id: "" <> id} = move}),
    do: {id, nil, Map.take(move, [:kind, :quantity, :before, :after])}

  defp record(%{variant_id: "" <> id} = payload),
    do: {id, nil, Map.take(payload, [:product_id, :state])}

  defp record(_names_no_record), do: nil

  defp said(value) when is_atom(value) and not is_nil(value), do: to_string(value)
  defp said(value) when is_binary(value) or is_number(value), do: value
  defp said(_nothing_to_say), do: nil

  defp plain(facts) do
    for {name, value} <- facts, said = said(value), into: %{}, do: {to_string(name), said}
  end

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
