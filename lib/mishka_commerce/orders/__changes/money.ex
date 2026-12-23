# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.Money do
  @moduledoc """
  Writes how the money of an order stands. The amounts come from `MishkaCommerce.Orders.Counting`, inside the lock of the
  order, so the last who counts is right. What stands as it did is written by nobody: the history has one line for each
  change, and the signal of the numbers says how much more was paid or given back.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Orders.Changes.Happened
  alias MishkaCommerce.Orders.Signals

  @counted [:payment_state, :paid_minor, :refunded_minor, :disputed]

  @impl true
  def change(changeset, _opts, _context) do
    before = Map.take(changeset.data, @counted)

    changeset
    |> paid_at()
    |> Changeset.after_action(fn changeset, order -> counted(changeset, order, before) end)
  end

  defp paid_at(%{data: %{paid_at: nil}} = changeset) do
    if Changeset.get_attribute(changeset, :payment_state) == :paid,
      do: Changeset.force_change_attribute(changeset, :paid_at, DateTime.utc_now()),
      else: changeset
  end

  defp paid_at(changeset), do: changeset

  defp counted(changeset, order, before) do
    if Map.take(order, @counted) == before,
      do: {:ok, order},
      else: changed(changeset, order, before)
  end

  defp changed(changeset, order, before) do
    now = DateTime.utc_now()

    facts = %{
      "payment_state" => to_string(order.payment_state),
      "paid_minor" => order.paid_minor,
      "refunded_minor" => order.refunded_minor,
      "currency" => order.currency
    }

    signal = %{
      order_id: order.id,
      test: order.test,
      currency: order.currency,
      paid_minor: order.paid_minor,
      refunded_minor: order.refunded_minor,
      more_paid_minor: order.paid_minor - before.paid_minor,
      more_refunded_minor: order.refunded_minor - before.refunded_minor,
      at: now
    }

    with {:ok, _event} <- Happened.write(order, :money, %{by: :money, facts: facts, at: now}),
         :ok <- Ash.Signals.emit(changeset, Signals, :order_money, signal, authorize?: false) do
      {:ok, Ash.Resource.put_metadata(order, :money_before, before)}
    end
  end
end
