# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.AtOnceTest do
  # No sandbox: each has a connection of their own, and what they do is committed.
  use ExUnit.Case, async: false

  import MishkaCommerce.Test.Buyers, only: [credit: 3, customer: 3]
  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Buyers
  alias MishkaCommerce.Orders.{Flow, Placing}
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Test.{AtOnce, Orders, Provider, Shop}

  defp shop, do: world() |> store(:kiln) |> person(:owner)

  test "six orders at once have six numbers in a row, and the test orders their own" do
    AtOnce.committed(fn ->
      world = shop()
      snapshot = snapshot(world)

      answers =
        AtOnce.run(6, fn _n ->
          Placing.by_hand(Ash.UUIDv7.generate(), snapshot, tenant: site_id(world))
        end)

      numbers = for {:ok, order} <- answers, do: order.number |> String.split("-") |> List.last()
      assert Enum.sort(numbers) == ~w(1001 1002 1003 1004 1005 1006)
    end)
  end

  test "one order asked for by six is one order" do
    AtOnce.committed(fn ->
      world = shop()
      snapshot = snapshot(world)
      id = Ash.UUIDv7.generate()
      answers = AtOnce.run(6, fn _n -> Placing.by_hand(id, snapshot, tenant: site_id(world)) end)

      assert [_one] = answers |> Enum.map(fn {:ok, order} -> order.number end) |> Enum.uniq()
      assert [_order] = MishkaCommerce.list_orders!(as(world))
    end)
  end

  test "the provider's word, the buyer who returns and the job, at once, are one order" do
    AtOnce.committed(fn ->
      world = Shop.shop()
      Orders.real(world)
      bank = Provider.start()
      checkout = Shop.opened(world, %{snapshot: snapshot(world)})
      id = Provider.pay(bank, checkout.checkout_id)

      AtOnce.run(4, fn
        1 -> Provider.tell(world, bank, id)
        2 -> Pay.place_order(checkout)
        _job -> Shop.drives(world)
      end)

      Shop.drives(world)
      assert [%{payment_state: :paid} = order] = MishkaCommerce.list_orders!(as(world))
      assert order.number |> String.ends_with?("-1001")
      assert [:placed, :money, :step] = kinds(thing(world, :sale, order))
    end)
  end

  defp kinds(world), do: world |> history(:sale) |> Enum.map(& &1.kind)

  test "an order moved by six at once is moved once, and written once" do
    AtOnce.committed(fn ->
      world = sold(shop(), :mug)
      order = thing(world, :mug)
      answers = AtOnce.run(6, fn _n -> MishkaCommerce.move_order(order, "packed", as(world)) end)

      assert Enum.all?(answers, &match?({:ok, %{step_key: "packed"}}, &1))
      assert [_once] = Enum.filter(history(world, :mug), &(&1.step_key == "packed"))
    end)
  end

  test "an order cancelled by six at once is ended once, and gives its store credit back once" do
    AtOnce.committed(fn ->
      world = shop() |> customer(:mara, email: "mara@example.com") |> credit(:mara, 1000)
      facts = [customer_id: thing(world, :mara).id, credit_minor: 1000, total_minor: 4000]
      world = sold(world, :mug, [paid: false] ++ facts)
      order = thing(world, :mug)

      answers =
        AtOnce.run(6, fn _n ->
          MishkaCommerce.cancel_order(order, %{end_reason: "Changed mind"}, as(world))
        end)

      assert Enum.count(answers, &match?({:ok, _ended}, &1)) == 1
      assert Buyers.credit(thing(world, :mara)).minor == 1000
    end)
  end

  test "steps added at once each have a place, and one name is there once" do
    AtOnce.committed(fn ->
      world = shop()

      answers =
        AtOnce.run(6, fn n ->
          facts = %{name: "Step #{div(n, 2)}", who: "packing", target_hours: 0, after: "paid"}
          MishkaCommerce.add_flow_step(facts, as(world))
        end)

      assert Enum.count(answers, &match?({:ok, _step}, &1)) == 4
      assert Enum.map(Flow.read(site_id(world)), & &1.position) == Enum.to_list(0..8)
    end)
  end
end
