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

  alias MishkaCommerce.Money
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Checkout, Payment, Settling}

  guardedstruct enforce: true do
    field :paid, struct(), doc: "Taken, whatever went back since."
    field :refunded, struct(), doc: "Given back, as the provider says."
    field :going_back, struct(), doc: "Asked to be given back, and not in the provider's sum yet."
    field :coming, struct(), doc: "Held on a card, or waited for by hand."
    field :owed, struct(), doc: "Still to be paid. Never below zero."
    field :to_ask, struct(), doc: "What a new payment may ask for: `owed` less `coming`."
    field :disputed, boolean(), doc: "Whether a buyer's bank asks for a payment of it back."
  end

  @doc "The figures of the order `order_id` that costs `total`."
  @spec of(String.t(), String.t(), Money.t()) :: t()
  def of(site_id, order_id, %Money{} = total) do
    payments =
      site_id
      |> rows(Payment, order_id)
      |> Enum.filter(&(&1.currency == total.currency))

    waits =
      for %{state: state} = attempt <- rows(site_id, Checkout, order_id),
          state in [:waiting, :held],
          into: %{},
          do: {attempt.payment_id, attempt.total_minor}

    count(payments, waits, total)
  end

  defp rows(site_id, resource, order_id) do
    resource
    |> Ash.Query.filter(order_id == ^order_id)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp count(payments, waits, total) do
    paid = Enum.sum_by(payments, &taken/1)
    refunded = Enum.sum_by(payments, &Pay.refunded(&1).minor)
    going_back = Enum.sum_by(payments, &going_back/1)
    coming = Enum.sum_by(payments, &max(Map.get(waits, &1.id, 0) - taken(&1), 0))
    owed = max(total.minor - paid + refunded + going_back, 0)

    {:ok, figures} =
      builder(%{
        paid: %{total | minor: paid},
        refunded: %{total | minor: refunded},
        going_back: %{total | minor: going_back},
        coming: %{total | minor: coming},
        owed: %{total | minor: owed},
        to_ask: %{total | minor: max(owed - coming, 0)},
        disputed: Enum.any?(payments, &Settling.disputed?/1)
      })

    figures
  end

  @doc "What the store took of a payment, in the smallest unit: a part, when only a part was taken."
  @spec taken(Payment.t()) :: non_neg_integer()
  def taken(%{amount_captured: %Decimal{} = taken} = payment),
    do: Pay.amount(%{payment | amount: taken}).minor

  def taken(%{status: status} = payment)
      when status in [:paid, :partially_refunded, :refunded],
      do: Pay.amount(payment).minor

  def taken(_no_money_yet), do: 0

  @doc "What is asked to be given back of a payment and is not in the provider's sum."
  @spec going_back(Payment.t()) :: non_neg_integer()
  def going_back(%{going_back: asked}) do
    for {_reference, %{"minor" => minor, "state" => state}} <- asked,
        state != "seen",
        reduce: 0 do
      sum -> sum + minor
    end
  end

  @doc "What can still be given back of a payment."
  @spec left(Payment.t()) :: non_neg_integer()
  def left(payment),
    do: max(taken(payment) - Pay.refunded(payment).minor - going_back(payment), 0)
end
