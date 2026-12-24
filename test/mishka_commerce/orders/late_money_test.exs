# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.LateMoneyTest do
  # Money that comes for an order after it was cancelled.
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue, only: [live: 2, variant: 2]
  import MishkaCommerce.Test.Pay, only: [by_hand?: 0, connected: 3, payments: 1, worked: 1]
  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Shop, except: [orders: 1, paid: 3]
  import MishkaCommerce.Test.Stock, only: [assert_stock: 3, stocked: 3]

  alias MishkaCommerce.Orders.{Counting, Order}
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.Moves
  alias MishkaCommerce.Test.{Orders, Provider, Shop}

  setup do
    world = shop() |> live(:mug) |> stocked(:mug, 3)
    Orders.real(world)
    %{world: world, bank: Provider.start()}
  end

  defp waits(world), do: sold(world, :sale, paid: false, lines: [line(world)])

  defp line(world) do
    %{id: id, product_id: product} = variant(world, :mug)
    costs = %{quantity: 1, unit: "50.00", total: "50.00"}
    Map.merge(costs, %{reference: "one", name: "Mug", product_id: product, variant_id: id})
  end

  defp owes(order), do: %{id: order.id, total: order.total}

  defp asked(world) do
    {:ok, %{checkout: checkout}} = rest(world, owes(thing(world, :sale)))
    checkout
  end

  defp cancels(world, order \\ nil) do
    order = order || thing(world, :sale)
    {:ok, _ended} = MishkaCommerce.cancel_order(order, %{end_reason: "Changed mind"}, as(world))
    world
  end

  defp assert_late(world, order, payment) do
    assert %{state: :ended, paid: "0.00"} = plain(now(world, order))
    ended = now(world, order)
    refute ended.payment_state in [:paid, :held, :part_paid]
    order_id = order.id
    assert %{order_id: nil, needs: :order_ended, late_order_id: ^order_id} = row(world, payment)
    assert payment in Enum.map(needs_you(world), & &1.provider_id)
    assert [%{provider_id: ^payment}] = Pay.late(site_id(world), order_id)
    ended
  end

  test "a cancel ends the open attempts, and what is paid on one goes back", context do
    %{world: world, bank: bank} = context
    world = waits(world)
    checkout = asked(world)
    assert_stock(world, :mug, on_shelf: 3, held: 1, to_sell: 2)
    cancels(world)
    assert %{state: :superseded} = Moves.now(checkout)

    %{provider_id: id} = Shop.paid(world, bank, checkout)
    drives(world)
    assert_late(world, thing(world, :sale), id)
    assert_stock(world, :mug, on_shelf: 3, held: 0, to_sell: 3)

    assert {:error, _not_acceptable} = Pay.accept(row(world, id), as(world))
    assert {:ok, %{status: :refunded}} = sent_back(world, row(world, id), as(world))
    assert needs_you(world) == []
    assert_stock(world, :mug, on_shelf: 3, held: 0, to_sell: 3)
  end

  test "an attempt nobody ended settles nothing either", %{world: world, bank: bank} do
    world = world |> waits() |> cancels()
    order = thing(world, :sale)
    checkout = asked(world)
    %{provider_id: id} = Shop.paid(world, bank, checkout)
    drives(world)
    assert_late(world, order, id)
    assert {:error, sentence} = rest(world, owes(order))
    assert sentence =~ "canceled"
  end

  test "nobody is asked to pay an order that is known to be cancelled", %{world: world} do
    world = world |> waits() |> cancels()
    assert {:error, sentence} = rest(world, Map.put(owes(thing(world, :sale)), :state, :ended))
    assert sentence =~ "canceled"
    assert attempts(world) == []
  end

  if by_hand?() do
    test "a transfer that arrives after the cancel waits for a person", %{world: world} do
      world = connected(world, "offline", mode: :live)

      opened(world, %{
        way: "offline:bank_transfer",
        snapshot: snapshot(world, lines: [line(world)])
      })

      worked(world)
      drives(world)
      [order] = Ash.read!(Order, tenant: site_id(world), authorize?: false)
      cancels(world, order)

      [payment] = payments(world)
      assert needs_you(world) == []
      Ash.update!(payment, %{}, [action: :mark_paid] ++ as(world))
      drives(world)
      assert_late(world, order, payment.provider_id)
      assert_stock(world, :mug, on_shelf: 3, held: 0, to_sell: 3)
    end
  end

  test "money held on a card after the cancel is let go", %{world: world, bank: bank} do
    world = world |> setting("commerce.pay.capture_when_sent", true) |> waits()
    checkout = asked(world)
    cancels(world)
    %{provider_id: id} = Shop.paid(world, bank, checkout)
    drives(world)
    assert row(world, id).status == :authorized
    assert_late(world, thing(world, :sale), id)
    assert {:ok, %{status: :canceled}} = sent_back(world, row(world, id), as(world))
  end

  test "an order whose money is held on a card is not cancelled", %{world: world, bank: bank} do
    world = world |> setting("commerce.pay.capture_when_sent", true) |> waits()
    Shop.paid(world, bank, asked(world))
    drives(world)
    assert %{payment_state: :held} = order = now(world, :sale)

    assert {:error, _holds_money} =
             MishkaCommerce.cancel_order(order, %{end_reason: "No"}, as(world))
  end
end
