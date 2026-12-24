# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.AtOnceTest do
  # No sandbox: each has a connection of their own, and what they do is committed.
  use ExUnit.Case, async: false

  import MishkaCommerce.Test.Buyers, only: [customer: 3, known: 2]
  import MishkaCommerce.Test.Catalogue, only: [live: 2]
  import MishkaCommerce.Test.Parcels
  import MishkaCommerce.Test.Returns
  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Stock, only: [assert_stock: 3, stocked: 3]
  import MishkaCommerce.Test.World

  alias MishkaCommerce.{Amount, Buyers, Returns}
  alias MishkaCommerce.Test.{AtOnce, Orders, Provider, Shop}

  defp shop(wants) do
    world = Shop.shop() |> live(:mug) |> stocked(:mug, 9)
    world = customer(world, :mara, email: "mara@example.com")
    Orders.real(world)
    bank = Provider.start()
    world = bought(world, :order, [mug: 2], paid: false)
    order = now(world, :order)
    {:ok, %{checkout: checkout}} = Shop.rest(world, %{id: order.id, total: order.total})
    Shop.paid(world, bank, checkout, %{})
    Shop.drives(world)

    world =
      world
      |> arrives(:order)
      |> buyer_asks(:back, :order, [mug: 2], wants: wants)
      |> does_return(:approve, :back)

    {world, bank}
  end

  test "a press sent four times gives the money once, and the shelf its pieces once" do
    AtOnce.committed(fn ->
      {world, bank} = shop(:money)

      came =
        AtOnce.run(4, fn _n -> MishkaCommerce.receive_return(thing(world, :back), as(world)) end)

      assert Enum.count(came, &match?({:ok, _return}, &1)) == 1
      assert_stock(world, :mug, on_shelf: 9)

      AtOnce.run(4, fn _n -> MishkaCommerce.settle_return(thing(world, :back).id, as(world)) end)
      Shop.drives(world)
      assert_return(world, :back, state: :settled, given: "20.00")
      assert %{refunded: "20.00"} = plain(now(world, :order))
      assert Provider.now(bank).over == 0
      assert [_one] = returned(world, :back).credit_notes
    end)
  end

  test "store credit and a refund of the same money at once come to no more than was paid" do
    AtOnce.committed(fn ->
      {world, bank} = shop(:credit)
      {:ok, _came} = MishkaCommerce.receive_return(thing(world, :back), as(world))
      order = thing(world, :order)

      AtOnce.run(2, fn
        1 -> MishkaCommerce.settle_return(thing(world, :back).id, as(world))
        2 -> MishkaCommerce.give_order_money_back(order.id, "a", as(world))
      end)

      Shop.drives(world)
      credit = world |> known(:mara) |> Buyers.credit()
      refunded = now(world, :order).refunded
      assert Amount.plain(Money.add!(credit, refunded)) == "20.00"
      assert Provider.now(bank).over == 0
    end)
  end

  test "one piece is asked for once" do
    AtOnce.committed(fn ->
      {world, _bank} = shop(:money)
      world = does_return(world, :take_back_approval, :back)
      world = does_return(world, :decline, :back, %{decline_reason: "It was used."})
      %{lines: [line]} = order = now(world, :order)
      given = %{reason: "mistake", pieces: [%{line_id: line.id, quantity: 2}]}
      answers = AtOnce.run(3, fn _n -> Returns.ask(order, given) end)
      assert Enum.count(answers, &match?({:ok, _return}, &1)) == 1
    end)
  end
end
