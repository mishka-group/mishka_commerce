# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.Money do
  @moduledoc """
  Writes how the money of an order stands. The amounts come from `MishkaCommerce.Orders.Counting`, inside the lock of the
  order, so the last who counts is right. What stands as it did is written by nobody: the history has one line for each
  change with how much more it was, and the signal of the numbers says it too.
  `sales` and `back` of that line are the same two as they are, below zero too: the numbers of a day are counted again from them.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Orders.Changes.Happened
  alias MishkaCommerce.Orders.Signals
  alias MishkaCommerce.Returns.Noting

  @counted [:payment_state, :paid, :refunded, :disputed]

  @impl true
  def change(changeset, _opts, _context) do
    before = Map.take(changeset.data, @counted)

    changeset
    |> paid_at()
    |> sold_at()
    |> Changeset.after_action(fn changeset, order -> counted(changeset, order, before) end)
  end

  defp paid_at(%{data: %{paid_at: nil}} = changeset) do
    if Changeset.get_attribute(changeset, :payment_state) == :paid,
      do: Changeset.force_change_attribute(changeset, :paid_at, DateTime.utc_now()),
      else: changeset
  end

  defp paid_at(changeset), do: changeset

  defp sold_at(%{data: %{sold_at: nil}} = changeset) do
    if Changeset.get_attribute(changeset, :payment_state) == :paid or
         Money.positive?(Changeset.get_attribute(changeset, :paid)),
       do: Changeset.force_change_attribute(changeset, :sold_at, DateTime.utc_now()),
       else: changeset
  end

  defp sold_at(changeset), do: changeset

  defp counted(changeset, order, before) do
    if Map.take(order, @counted) == before,
      do: {:ok, order},
      else: changed(changeset, order, before)
  end

  defp more(now, before), do: Amount.left(now, before)

  defp changed(changeset, order, before) do
    now = DateTime.utc_now()
    more_paid = Money.sub!(order.paid, before.paid)
    more_refunded = Money.sub!(order.refunded, before.refunded)

    facts = %{
      "payment_state" => to_string(order.payment_state),
      "paid" => Amount.kept(order.paid),
      "refunded" => Amount.kept(order.refunded),
      "more_paid" => Amount.kept(more(order.paid, before.paid)),
      "more_refunded" => Amount.kept(more(order.refunded, before.refunded)),
      "sales" => Amount.kept(Money.sub!(more_paid, more_refunded)),
      "back" => Amount.kept(more_refunded)
    }

    signal = %{
      order_id: order.id,
      test: order.test,
      paid: order.paid,
      refunded: order.refunded,
      more_paid: more_paid,
      more_refunded: more_refunded,
      at: now
    }

    with {:ok, _event} <- Happened.write(order, :money, %{by: :money, facts: facts, at: now}),
         {:ok, _note} <- Noting.write(order, more(order.refunded, before.refunded), :money),
         :ok <- Ash.Signals.emit(changeset, Signals, :order_money, signal, authorize?: false) do
      {:ok, Ash.Resource.put_metadata(order, :money_before, before)}
    end
  end
end
