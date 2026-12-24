# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.Desk do
  @moduledoc """
  One order as the person at the desk sees it: what to do next, what waits for them, how its money stands and what they may do to it.
  `of/2` reads it, and the page draws it. A button the person may not press is not in it; the resource refuses it too.

  `next` is the one main button. There is none for an order that waits for money, whose payment failed, is disputed or went back, and
  for one that is over.
  """

  use GuardedStruct
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Amount, Orders, Pay}
  alias MishkaCommerce.Orders.{Changing, Facts, GivingBack, Paying, Sold}
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Pay.Keys
  alias MishkaCommerce.Plugin.OrderDocument
  alias MishkaCommerceWeb.Parts.Orders.{OrderMoves, OrderWords}

  guardedstruct do
    field :steps, list(map()), default: []

    sub_field :next, struct() do
      field :event, String.t(), enforce: true
      field :to, String.t(), enforce: false
      field :label, String.t(), enforce: true
      field :icon, String.t(), default: "check"
    end

    sub_field :can, struct(), enforce: true do
      field :hold, boolean(), default: false
      field :release, boolean(), default: false
      field :refund, boolean(), default: false

      field :cancel, atom(),
        enforce: false,
        doc: "`:now`, or `:refund` when its money goes back first."

      field :change, boolean(), default: false
      field :place, boolean(), default: false
      field :link, boolean(), default: false
      field :came, boolean(), default: false
      field :go_on, boolean(), default: false
      field :answer, boolean(), default: false
      field :give_back, boolean(), default: false
      field :slip, boolean(), default: false
      field :note, boolean(), default: true
      field :customer, boolean(), default: false
      field :product, boolean(), default: false
    end

    sub_field :money, struct(), enforce: true do
      field :total, struct(), enforce: true
      field :paid, struct(), enforce: true
      field :refunded, struct(), enforce: true
      field :going_back, struct(), enforce: true
      field :missing, struct(), enforce: true
      field :left, struct(), enforce: true, doc: "What can still go back."
      field :held, struct(), enforce: true, doc: "Only held on a card."
      field :too_much, struct(), enforce: true
      field :fees, struct(), enforce: false, doc: "What the providers took, when they say it."
      field :tax, struct(), enforce: false, doc: "What of the money the store hands on as tax."
      field :kept, struct(), enforce: true
      field :so_far, boolean(), default: false, doc: "Whether more of its money is still to come."
      field :by_hand, boolean(), default: false, doc: "Whether a person hands the money back."
    end

    field :payments, list(struct()), default: []
    field :late, list(struct()), default: [], doc: "Money of it that needs a person."
    field :papers, list(struct()), default: []
    field :silent, list(String.t()), default: [], doc: "Plugins whose papers did not come."
  end

  @doc "The order of the page as `user` sees it. The order has its lines loaded."
  @spec of(struct(), map()) :: t()
  def of(%{site_id: site_id} = order, user) do
    payments = GivingBack.payments(order)
    late = GivingBack.needing(order)
    money = money(order, payments)
    waiting = Paying.waiting(order)
    {papers, silent} = order |> Facts.of() |> OrderDocument.papers(site_id)

    {:ok, desk} =
      %{
        steps: steps(order),
        next: OrderMoves.may?(user, :order_move) && next(order),
        can: can(order, user, money, waiting),
        money: money,
        payments: payments,
        late: late,
        papers: papers,
        silent: silent
      }
      |> Map.reject(fn {_name, value} -> value in [nil, false] end)
      |> builder()

    desk
  end

  ## The steps

  defp steps(order) do
    for stop <- Orders.stops(order) do
      %{
        label: label(order, stop),
        state: state(order, stop),
        at: if(not unpaid?(order, stop), do: stop.at)
      }
    end
  end

  defp unpaid?(%{payment_state: state}, %{key: "paid", reached: true}),
    do: state in [:on_delivery, :part_paid]

  defp unpaid?(_order, _stop), do: false

  defp label(%{payment_state: :on_delivery}, %{key: "paid", reached: true}),
    do: gettext("Not paid yet")

  defp label(%{payment_state: :part_paid}, %{key: "paid", reached: true}),
    do: gettext("Not all is paid")

  defp label(order, %{key: "packed", label: label}),
    do: if(Path.pickup?(order), do: gettext("Ready"), else: label)

  defp label(order, %{key: "delivered", label: label}),
    do: if(Path.pickup?(order), do: gettext("Handed over"), else: label)

  defp label(_order, %{label: label}), do: label

  defp state(%{step_key: key, state: :done}, %{key: key}), do: :done
  defp state(%{step_key: key}, %{key: key}), do: :now
  defp state(order, %{reached: true} = stop), do: if(unpaid?(order, stop), do: :next, else: :done)
  defp state(_order, _ahead), do: :next

  @doc "The main button of the order for somebody who may move it, or nil."
  @spec next(struct()) :: map() | nil
  def next(%{state: :on_hold, disputed: false}),
    do: %{event: "release", label: gettext("Release the hold"), icon: "play"}

  def next(%{state: :open, disputed: false, payment_state: state} = order)
      when state not in [:refunded, :failed] do
    with true <- order.stage != :placed and Path.cleared?(order),
         %{key: key} = step <- Orders.next(order) do
      %{event: "step", to: key, label: button(step, order), icon: icon(key)}
    else
      _waits -> nil
    end
  end

  def next(_nothing_to_do), do: nil

  defp button(%{key: "packed"}, order) do
    if Path.pickup?(order), do: gettext("Ready for pickup"), else: gettext("Mark as packed")
  end

  defp button(%{key: "shipped"}, _order), do: gettext("Mark as sent")

  defp button(%{key: "delivered"}, order) do
    if Path.pickup?(order), do: gettext("Handed over"), else: gettext("Mark as delivered")
  end

  defp button(%{label: label}, _order), do: gettext("Done: {$step}", step: label)

  defp icon("packed"), do: "box"
  defp icon("shipped"), do: "truck"
  defp icon(_another), do: "check"

  ## What the person may do

  defp can(order, user, money, waiting) do
    may = &OrderMoves.may?(user, &1)

    %{
      give_back: may.(:refund) and may.(:payment),
      slip:
        order.state != :ended and order.payment_state != :refunded and
          Enum.any?(order.lines, & &1.delivered),
      note: true,
      customer: order.customer_id != nil and may.(:customer),
      product: may.(:catalogue)
    }
    |> Map.merge(can_move(order, may))
    |> Map.merge(can_change(order, may))
    |> Map.merge(can_pay(order, may, money, waiting))
    |> Map.reject(fn {_name, value} -> is_nil(value) end)
  end

  defp can_move(%{state: state, stage: stage} = order, may) do
    risky? = order.risk in [:elevated, :highest] and order.risk_answered_at == nil

    %{
      hold:
        may.(:order_move) and state == :open and stage in [:placed, :paid, :packed] and
          order.payment_state != :refunded,
      release: may.(:order_move) and state == :on_hold,
      answer: may.(:order_move) and state == :open and risky?
    }
  end

  defp can_change(order, may) do
    has_place? = order.ship_to != nil and not Path.pickup?(order)

    %{
      change: may.(:order_place) and Changing.may(order) == :ok,
      place: may.(:order_place) and has_place? and Changing.may_move(order) == :ok
    }
  end

  defp can_pay(order, may, money, waiting) do
    can = %{
      refund: may.(:refund) and Money.positive?(money.left),
      came: waiting != nil and may.(:payment)
    }

    if order.state in [:open, :on_hold],
      do: Map.merge(can, can_while_open(order, may, money)),
      else: can
  end

  defp can_while_open(order, may, money) do
    has_money? = Money.positive?(money.left) or Money.positive?(money.held)

    %{
      cancel: if(may.(:order_cancel), do: cancel(has_money?, may.(:refund))),
      go_on: may.(:payment) and part_paid?(order),
      link: may.(:order_place) and owes?(order) and Paying.ways(order, :link) != []
    }
  end

  defp part_paid?(order), do: order.payment_state == :part_paid and order.goes_on_unpaid_at == nil

  defp owes?(%{total: total} = order),
    do: order.payment_state in [:awaiting, :failed, :part_paid] and Money.positive?(total)

  defp cancel(false, _may_refund), do: :now
  defp cancel(true, true), do: :refund
  defp cancel(true, false), do: nil

  ## The money

  defp money(%{id: id, site_id: site_id} = order, payments) do
    total = order.total
    figures = Pay.figures(site_id, id, total, if(order.test, do: :test, else: :live))
    fees = for %{fee: %Money{} = fee} <- payments, do: fee
    fee = Amount.total(fees, total.currency)
    stays = Amount.left(figures.paid, Money.add!(figures.refunded, figures.going_back))
    tax = tax_of(order, stays)
    missing = Path.missing(order)

    %{
      total: total,
      paid: figures.paid,
      refunded: figures.refunded,
      going_back: figures.going_back,
      missing: missing,
      so_far: Money.positive?(missing) and order.state != :ended,
      left: GivingBack.left(order),
      held: GivingBack.held(order),
      too_much: Changing.too_much(order),
      fees: fees != [] && fee,
      tax: Money.positive?(tax) && tax,
      kept: Amount.left(stays, Money.add!(fee, tax)),
      by_hand:
        Enum.any?(
          payments,
          &(Keys.by_hand?(&1.provider) and Money.positive?(Pay.Figures.left(&1)))
        )
    }
    |> Map.reject(fn {_name, value} -> value == false end)
  end

  defp tax_of(%{total: total, tax_total: tax}, stays) do
    if Money.zero?(total) or Money.zero?(tax),
      do: Money.zero(total),
      else:
        tax
        |> Money.mult!(Money.min!(stays, total).amount)
        |> Money.div!(total.amount)
        |> Amount.round()
  end

  ## The buyer

  @doc "How often the buyer of the order bought here and what they spent, or nil for a buyer with no page of their own."
  @spec buyer(struct()) :: Sold.to_buyer() | nil
  def buyer(%{customer_id: nil}), do: nil

  def buyer(%{customer_id: id, site_id: site_id, total: total}) do
    Sold.to_buyer(id, to_string(total.currency), site_id)
  end

  @doc "The way the order was paid, in words."
  @spec way(struct()) :: String.t()
  def way(order), do: OrderWords.paid_by(order)
end
