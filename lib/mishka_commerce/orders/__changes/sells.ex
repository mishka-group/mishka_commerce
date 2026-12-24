# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.Sells do
  @moduledoc """
  Tells the numbers what an order adds to the day it was sold on (`:order_sold` of `MishkaCommerce.Orders.Signals`), in the
  transaction of the action, and only when that changed.

  An order is sold from the moment the store has some of its money, or at once when it costs nothing (`sold_at`). One whose money
  went back whole, or that was cancelled, is sold no more, and takes what it added off that same day.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.{Amount, Orders.Signals}

  @amounts [:total, :items, :discount, :delivery_price, :tax_total]

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.before_action(&Changeset.put_context(&1, :sold_before, adds(&1.data)))
    |> Changeset.after_action(fn changeset, order ->
      with :ok <- told(changeset, order, changeset.context.sold_before), do: {:ok, order}
    end)
  end

  defp told(changeset, %{id: id, test: test, sold_at: at} = order, before) do
    more = less(adds(order), before)

    if Enum.all?(more, &nothing?/1),
      do: :ok,
      else:
        Ash.Signals.emit(
          changeset,
          Signals,
          :order_sold,
          Map.merge(more, %{order_id: id, test: test, at: at}),
          authorize?: false
        )
  end

  defp adds(order) do
    if sold?(order) do
      order |> Map.take([:units | @amounts]) |> Map.put(:orders, 1)
    else
      nothing = Amount.of(order.total.currency, 0)
      Map.merge(Map.new(@amounts, &{&1, nothing}), %{units: 0, orders: 0})
    end
  end

  @doc "Whether the order counts as sold."
  @spec sold?(struct()) :: boolean()
  def sold?(%{sold_at: at, payment_state: payment, state: state}),
    do: not is_nil(at) and payment != :refunded and state != :ended

  defp less(now, before) do
    Map.new(now, fn
      {name, %Money{} = amount} -> {name, Money.sub!(amount, Map.fetch!(before, name))}
      {name, number} -> {name, number - Map.fetch!(before, name)}
    end)
  end

  defp nothing?({_name, %Money{} = amount}), do: Money.zero?(amount)
  defp nothing?({_name, number}), do: number == 0
end
