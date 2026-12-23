# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Orders do
  @moduledoc """
  Whoever writes orders, for the tests about money: an order is an id and what it costs, kept by an agent once its
  transaction is over, as the lane of the orders keeps a row.

      orders = Orders.open(world, &Snapshot.total/1)

  The price is worked out from what the buyer had in the cart, never from the attempt that is settled.
  `next/2` says how the next order goes: `:crash` (after the settling, before the commit), `:another` (it forgets the
  order the cart has) or `{:refuse, sentence}`.

  A test that wants the shop's own orders says so with `real/1`: `MishkaCommerce.Orders.Placing` then writes them. One that says
  neither has a shop where nobody writes any.
  """

  @behaviour MishkaCommerce.Pay.Placing

  import MishkaCommerce.Test.World, only: [site_id: 1]

  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Orders
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Checkout, Placing}
  alias MishkaCommerce.Test.Desk

  @desk "test:orders"
  @moved "test:orders:money"

  def open(world, price) do
    {:ok, agent} = Agent.start_link(fn -> %{orders: %{}, said: [], next: nil} end)
    :ok = Desk.keep(site_id(world), @desk, &write(agent, price, &1))
    agent
  end

  @doc "The orders of the current store are the shop's own."
  def real(world) do
    :ok = Desk.keep(site_id(world), @desk, &Orders.Placing.place(&1.checkout, &1.payment))
    :ok = Desk.keep(site_id(world), @moved, &Orders.Placing.money_moved(&1, site_id(world)))
    world
  end

  @doc "The orders by their cart: `%{id:, total:}`."
  def all(agent), do: Agent.get(agent, & &1.orders)

  @doc "What the gate said each time, the last first: `{order_id, :ok}`."
  def said(agent), do: Agent.get(agent, & &1.said)

  def next(agent, how), do: Agent.update(agent, &%{&1 | next: how})

  def costs(agent, cart, total),
    do: Agent.update(agent, &put_in(&1, [:orders, cart, :total], total))

  @impl true
  def place(%{site_id: site_id} = checkout, payment) do
    case Desk.kept(site_id, @desk) do
      nil -> {:error, :nobody_writes_orders}
      write -> write.(%{checkout: checkout, payment: payment})
    end
  end

  @impl true
  def money_moved(order_id, site_id) do
    case Desk.kept(site_id, @moved) do
      nil -> {:ok, :nobody_counts}
      count -> count.(order_id)
    end
  end

  defp write(agent, price, %{checkout: checkout, payment: payment}) do
    {how, orders} = Agent.get_and_update(agent, &{{&1.next, &1.orders}, %{&1 | next: nil}})
    had = orders[checkout.cart_id]
    order = order(how, had, checkout, price)

    case {how, had} do
      {{:refuse, _sentence} = refused, nil} -> refused
      _go_on -> agent |> settled(checkout, payment, order, how)
    end
  end

  defp order(:another, _had, %{for_order_id: nil} = checkout, price), do: new(checkout, price)
  defp order(_how, nil, checkout, price), do: new(checkout, price)
  defp order(_how, had, _checkout, _price), do: had

  defp new(checkout, price), do: %{id: Ecto.UUID.generate(), total: price.(Snapshot.of(checkout))}

  defp settled(agent, %{cart_id: cart} = checkout, payment, order, how) do
    asked = Map.merge(order, %{cart_id: cart, cart_version: checkout.cart_version})

    answer =
      Placing.all_or_nothing(Checkout, fn ->
        case {Pay.settle(checkout, payment, asked), how} do
          {{:error, _reason} = refused, _how} -> refused
          {_said, :crash} -> raise "the shop fell over"
          {answer, _how} -> answer
        end
      end)

    with {state, %Checkout{}} <- answer do
      Agent.update(agent, fn now ->
        %{
          now
          | orders: Map.put_new(now.orders, cart, order),
            said: [{order.id, state} | now.said]
        }
      end)
    end

    answer
  end
end
