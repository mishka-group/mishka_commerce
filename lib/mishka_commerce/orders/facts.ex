# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Facts do
  @moduledoc """
  An order as plugins and Automation are told of it: what was bought, for how much and how far it is. There is no email, no
  name, no address and nothing a person wrote in it. A plugin that has to know more reads the order by its `id`, as whoever it
  works for.

      %{order: %Facts{number: "KC-10482", step: "packed"}, step: "packed", from: "paid"}

  Every `commerce:order:*` event has it as `order`. For `commerce:order:before_place` there is no `number` yet.
  """

  use GuardedStruct

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Events
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Orders.{Order, OrderLine}

  guardedstruct do
    field :id, String.t(), enforce: true
    field :number, String.t()
    field :test, boolean(), default: false
    field :channel, atom(), default: :checkout
    field :customer_id, String.t()
    field :currency, String.t(), enforce: true
    field :language, String.t()
    field :country, String.t(), doc: "Where it goes."
    field :delivery, String.t(), doc: "The key of the way it is sent."
    field :discount_code, String.t()
    field :items, Money.t(), enforce: true
    field :discount, Money.t(), enforce: true
    field :delivery_price, Money.t(), enforce: true
    field :tax_total, Money.t(), enforce: true
    field :credit, Money.t(), enforce: true
    field :total, Money.t(), enforce: true
    field :payment_way, String.t()
    field :payment_state, atom()
    field :paid, Money.t(), enforce: true
    field :refunded, Money.t(), enforce: true
    field :state, atom()
    field :step, String.t()
    field :placed_at, DateTime.t()

    sub_field :lines, list(struct()), structs: true, default: [] do
      field :reference, String.t(), enforce: true
      field :product_id, String.t()
      field :variant_id, String.t()
      field :sku, String.t()
      field :kind, String.t()
      field :quantity, integer(), enforce: true
      field :total, Money.t(), enforce: true
    end
  end

  @amounts ~w(items discount delivery_price tax_total credit total)a
  @same [:id, :test, :channel, :customer_id, :language, :discount_code] ++ @amounts
  @kept [:number, :payment_way, :payment_state, :paid, :refunded, :state, :placed_at]
  @line [:reference, :product_id, :variant_id, :sku, :kind, :quantity, :total]

  @doc "The facts of a stored order, its lines read when they are not there."
  @spec of(struct()) :: t()
  def of(order) do
    %{lines: lines} = order = with_lines(order)

    built(
      order
      |> Map.take(@same ++ @kept)
      |> Map.merge(%{
        step: order.step_key,
        country: Shapes.at(order.ship_to, :country),
        delivery: Shapes.at(order.delivery, :key)
      }),
      lines
    )
  end

  @doc "The facts of an order that is about to be placed as `id`, from what is bought."
  @spec of_snapshot(Snapshot.t(), map()) :: t()
  def of_snapshot(%Snapshot{} = snapshot, about) do
    nothing = Amount.of(snapshot.currency, 0)

    snapshot
    |> Map.take(@same)
    |> Map.merge(%{
      paid: nothing,
      refunded: nothing,
      country: snapshot.ship_to && snapshot.ship_to.country,
      delivery: snapshot.delivery && snapshot.delivery.key
    })
    |> Map.merge(about)
    |> built(snapshot.lines)
  end

  defp with_lines(%{lines: lines} = order) when is_list(lines), do: order

  defp with_lines(%{id: id, site_id: site_id} = order) do
    lines =
      OrderLine
      |> Ash.Query.for_read(:my_lines, %{order_id: id}, tenant: site_id, authorize?: false)
      |> Ash.read!()

    %{order | lines: lines}
  end

  defp built(facts, lines) do
    {:ok, built} =
      facts
      |> Map.reject(fn {_name, value} -> is_nil(value) end)
      |> Map.merge(%{currency: to_string(facts.total.currency), lines: Enum.map(lines, &line/1)})
      |> builder()

    built
  end

  defp line(line),
    do: line |> Map.take(@line) |> Map.reject(fn {_name, value} -> is_nil(value) end)

  @doc "What a notice about the order has."
  @spec payload(struct()) :: map()
  def payload(order), do: %{order: of(order)}

  @doc """
  What the notice that an order was placed has: the order as it is stored, so one that was paid as it was placed says so. The notice is
  told after the commit.
  """
  @spec placed(struct()) :: map()
  def placed(%{id: id, site_id: site_id}),
    do: Order |> Ash.get!(id, tenant: site_id, authorize?: false) |> payload()

  @doc "What a question about an action on an order has."
  @spec asked(Ash.Changeset.t(), map() | nil) :: {:ok, map()}
  def asked(%{data: order, action: %{name: name}}, _actor),
    do: {:ok, %{order: of(order), change: name}}

  @doc "The news of a move: that the step is done, or that the order changed when it went back. Nothing when it stood there."
  @spec step_news(struct()) :: [{String.t(), map()}]
  def step_news(%{__metadata__: %{moved: {:step, from}, reached: reached}, step_key: key} = order) do
    [{Events.order_step_done(), %{order: of(order), step: key, from: from, reached: reached}}]
  end

  def step_news(%{__metadata__: %{moved: {:step_back, _from}}} = order),
    do: [{Events.order_changed(), payload(order)}]

  def step_news(_there_already), do: []

  @doc "The news of an order the area ended by itself. Nothing while it waits on."
  @spec end_news(struct()) :: [{String.t(), map()}]
  def end_news(%{state: :ended} = order), do: [{Events.order_changed(), payload(order)}]
  def end_news(_waits_on), do: []

  @doc "The news of money: that the order is paid now, and that something of it went back."
  @spec money_news(struct()) :: [{String.t(), map()}]
  def money_news(%{__metadata__: %{money_before: before}} = order) do
    paid? = order.payment_state == :paid and before.payment_state != :paid
    back? = Amount.compare(order.refunded, before.refunded) == :gt

    bought? = paid? and order.cart_id != nil

    if(paid?, do: [{Events.order_paid(), payload(order)}], else: []) ++
      if(bought?, do: [{Events.checkout_paid(), payload(order)}], else: []) ++
      if back?, do: [{Events.order_refunded(), payload(order)}], else: []
  end

  def money_news(_as_it_was), do: []
end
