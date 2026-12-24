# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Figures do
  @moduledoc """
  How the money of one order stands, counted from its payments: what was taken, what went back, what is still to come
  and what is owed. An order asks for them (`MishkaCommerce.Pay.figures/3`) to say whether one line is still paid, and
  every payment of it is opened for no more than `owed`.

  `owed` is the total less what the store has now, so what was given back is owed again: give a total without the
  things that came back. Every amount is of the order's currency.
  """

  use GuardedStruct

  require Ash.Query

  alias MishkaCommerce.{Amount, Pay}
  alias MishkaCommerce.Pay.{Checkout, GoingBack, Payment, Settling}

  guardedstruct enforce: true do
    field :paid, struct(), doc: "Taken, whatever went back since."
    field :refunded, struct(), doc: "Given back, as the provider says."
    field :going_back, struct(), doc: "Asked to be given back, and not in the provider's sum yet."

    field :credited, struct(),
      doc:
        "Kept for good, since the buyer got store credit for it (`MishkaCommerce.Returns.Settling`)."

    field :coming, struct(), doc: "Held on a card, or waited for by hand."
    field :owed, struct(), doc: "Still to be paid. Never below zero."
    field :to_ask, struct(), doc: "What a new payment may ask for: `owed` less `coming`."
    field :disputed, boolean(), doc: "Whether a buyer's bank asks for a payment of it back."

    field :risk, atom(),
      enforce: false,
      doc:
        "How risky the providers find the money they have: `:normal`, `:elevated`, `:highest`, or nothing when none says."
  end

  @doc """
  The figures of the order `order_id` that costs `total`. With a `key_set` only the money of those keys is counted, so a
  test card pays nothing of a real order.
  """
  @spec of(String.t(), String.t(), Money.t(), :test | :live | nil) :: t()
  def of(site_id, order_id, %Money{currency: currency} = total, key_set \\ nil) do
    payments =
      site_id
      |> rows(Payment, order_id)
      |> Enum.filter(&(&1.currency == to_string(currency) and key_set in [nil, &1.key_set]))

    waits =
      for %{state: state, total: %{currency: ^currency} = asked} = attempt <-
            rows(site_id, Checkout, order_id),
          state in [:waiting, :held],
          into: %{},
          do: {attempt.payment_id, asked}

    count(payments, waits, total)
  end

  defp rows(site_id, resource, order_id) do
    resource
    |> Ash.Query.filter(order_id == ^order_id)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp count(payments, waits, %{currency: currency} = total) do
    paid = together(payments, currency, &taken/1)
    refunded = together(payments, currency, &Pay.refunded/1)
    going_back = together(payments, currency, &GoingBack.asked/1)
    coming = together(payments, currency, &still_to_come(&1, waits[&1.id]))
    owed = total |> Money.add!(refunded) |> Money.add!(going_back) |> Amount.left(paid)

    {:ok, figures} =
      builder(%{
        paid: paid,
        refunded: refunded,
        going_back: going_back,
        credited: together(payments, currency, &credited/1),
        coming: coming,
        owed: owed,
        to_ask: Amount.left(owed, coming),
        disputed: Enum.any?(payments, &Settling.disputed?/1),
        risk: risk(payments)
      })

    figures
  end

  defp together(payments, currency, of_one),
    do: payments |> Enum.map(of_one) |> Amount.total(currency)

  defp still_to_come(%{currency: currency}, nil), do: Amount.of(currency, 0)
  defp still_to_come(payment, asked), do: Amount.left(asked, taken(payment))

  @risks [{"highest", :highest}, {"elevated", :elevated}, {"normal", :normal}]
  @has_money [:paid, :authorized, :partially_refunded, :refunded]

  defp risk(payments) do
    levels = for %{status: status, risk_level: level} <- payments, status in @has_money, do: level
    Enum.find_value(@risks, fn {level, risk} -> level in levels && risk end)
  end

  @doc "What the store took of a payment: a part, when only a part was taken."
  @spec taken(Payment.t()) :: Money.t()
  def taken(%{amount_captured: %Decimal{} = taken} = payment),
    do: Pay.amount(%{payment | amount: taken})

  def taken(%{status: status} = payment)
      when status in [:paid, :partially_refunded, :refunded],
      do: Pay.amount(payment)

  def taken(%{currency: currency}), do: Amount.of(currency, 0)

  @doc "What can still be given back of a payment."
  @spec left(Payment.t()) :: Money.t()
  def left(payment) do
    back = Money.add!(Pay.refunded(payment), GoingBack.asked(payment))
    payment |> taken() |> Amount.left(back) |> Amount.left(credited(payment))
  end

  @doc "What the store keeps of a payment for good, since its buyer got store credit for it."
  @spec credited(Payment.t()) :: Money.t()
  def credited(%{credited: credited, currency: currency}), do: Amount.of(currency, credited)
end
