# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Counting do
  @moduledoc """
  How the money of an order stands, always counted again from its payments (`MishkaCommerce.Pay.figures/3`) and never added up
  from messages, so one that comes twice, late or in another order changes nothing. Only money of the order's own kind counts: test
  money for a test order, real money for a real one.

  | `payment_state` | When |
  |---|---|
  | `:awaiting` | nothing came yet, a transfer for example |
  | `:on_delivery` | nothing came, and it is paid at the door or at the pickup |
  | `:held` | the money is held on the card, all of it or what was missing |
  | `:part_paid` | less came than the order costs. It goes no further, until a person says so (`:go_on_unpaid`) |
  | `:paid` | all of it is there, or it costs nothing |
  | `:partly_refunded`, `:refunded` | a part or all of what came went back |
  | `:failed` | nothing came and nothing will |

  Money a provider finds very risky puts an order that is not packed yet on hold, once, while the store wants that
  (`commerce.orders.hold_risky`). Who releases it has answered the risk.

  The first money that lets an order go on brings it to the step Paid, whoever counts first
  (`MishkaCommerce.Orders.Helpers.Path.cleared?/1`).
  """

  require Ash.Query

  alias MishkaCommerce.{Amount, Events, Pay, Settings}
  alias MishkaCommerce.Money, as: Old
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Pay.Checkout
  alias MishkaCommerce.Resources.Changes.Ask

  @at_the_door ~w(cash_on_delivery pay_at_pickup)

  @doc "What the buyer pays for the order."
  @spec total(struct()) :: Money.t()
  def total(%{total_minor: minor, currency: currency}), do: Old.at(minor, currency)

  @doc "Counts the money of an order and writes it, in one transaction. nil for an order the store has not."
  @spec count(String.t(), String.t()) :: {:ok, Order.t() | nil} | {:error, term()}
  def count(order_id, site_id) do
    Ash.transact(Order, fn ->
      case locked(order_id, site_id) do
        nil -> nil
        order -> counted(order)
      end
    end)
  end

  @doc "The order as it is now, locked until the transaction ends, or nil."
  @spec locked(String.t(), String.t()) :: Order.t() | nil
  def locked(order_id, site_id) do
    Ash.get!(Order, order_id,
      tenant: site_id,
      authorize?: false,
      not_found_error?: false,
      lock: :for_update
    )
  end

  defp counted(%{id: id, site_id: site_id} = unread) do
    order = %{unread | payment_way: unread.payment_way || paid_with(unread)}
    figures = Pay.figures(site_id, id, total(order), keys(order))

    counted = %{
      payment_way: order.payment_way,
      payment_state: state(order, figures),
      paid_minor: Old.from_pay(figures.paid).minor,
      refunded_minor: Old.from_pay(figures.refunded).minor,
      disputed: figures.disputed,
      risk: figures.risk
    }

    with {:ok, order} <- written(unread, :system_count, counted),
         {:ok, order} <- on_its_way(order),
         {:ok, order} <- risky(order),
         do: order
  end

  @doc "The key of the way the last payment of the order was made with, or nil."
  @spec paid_with(struct()) :: String.t() | nil
  def paid_with(%{id: id, site_id: site_id}) do
    Checkout
    |> Ash.Query.filter(order_id == ^id and not is_nil(payment_id))
    |> Ash.Query.sort(id: :desc)
    |> Ash.Query.limit(1)
    |> Ash.Query.select([:way])
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> case do
      %{way: way} -> way
      nil -> nil
    end
  end

  defp risky(%{risk: :highest, risk_answered_at: nil, state: :open, stage: stage} = order)
       when stage in [:placed, :paid] do
    if Settings.get("commerce.orders.hold_risky", order.site_id) == true,
      do: written(order, :hold_for_risk, %{}, Ask.told(Events.order_before_change())),
      else: {:ok, order}
  end

  defp risky(order), do: {:ok, order}

  @doc """
  Brings an open order whose money lets it go on from Placed to Paid, and to Delivered when its buyer has it already. Any other
  stays as it is.
  """
  @spec on_its_way(Order.t()) :: {:ok, Order.t()} | {:error, term()}
  def on_its_way(%{step_key: "placed", state: :open} = order) do
    with true <- Path.cleared?(order) || {:ok, order},
         {:ok, order} <- reached(order, "paid"),
         true <- Path.handed?(order) || {:ok, order},
         do: reached(order, "delivered")
  end

  def on_its_way(order), do: {:ok, order}

  defp reached(order, key),
    do: written(order, :system_reach, %{to: key}, Ask.told(Events.order_before_step()))

  defp written(order, action, input, context \\ %{}) do
    Ash.update(order, input,
      action: action,
      tenant: order.site_id,
      authorize?: false,
      context: context
    )
  end

  defp state(order, %{paid: paid} = figures) do
    cond do
      Money.positive?(paid) -> with_money(order, total(order), figures)
      Money.zero?(total(order)) -> :paid
      true -> without_money(order, Money.positive?(figures.coming))
    end
  end

  defp without_money(order, coming?) do
    cond do
      coming? and held?(order) -> :held
      coming? and at_the_door?(order) -> :on_delivery
      coming? -> :awaiting
      attempts?(order, [:closed]) -> :failed
      true -> :awaiting
    end
  end

  defp with_money(order, total, %{paid: paid, refunded: refunded, coming: coming}) do
    short? = Amount.compare(paid, total) == :lt

    cond do
      Amount.compare(refunded, paid) != :lt -> :refunded
      Money.positive?(refunded) -> :partly_refunded
      short? and enough?(paid, coming, total) and held?(order) -> :held
      short? -> :part_paid
      true -> :paid
    end
  end

  defp enough?(paid, coming, total),
    do: paid |> Money.add!(coming) |> Amount.compare(total) != :lt

  @doc "Whether money for the order is held on a card."
  @spec held?(struct()) :: boolean()
  def held?(order), do: attempts?(order, [:held])

  defp keys(%{test: true}), do: :test
  defp keys(_real), do: :live

  defp attempts?(%{id: id, site_id: site_id} = order, states) do
    Checkout
    |> Ash.Query.filter(order_id == ^id and state in ^states and key_set == ^keys(order))
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  defp at_the_door?(%{payment_way: "" <> way}),
    do: way |> String.split(":") |> List.last() |> Kernel.in(@at_the_door)

  defp at_the_door?(_free), do: false
end
