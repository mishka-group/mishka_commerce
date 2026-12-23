# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.AtOnceTest do
  # No sandbox: each has a connection of their own, and what they do is committed.
  use ExUnit.Case, async: false

  import MishkaCommerce.Test.Buyers, only: [credit: 3, customer: 3]
  import MishkaCommerce.Test.Catalogue, only: [live: 2, variant: 2]
  import MishkaCommerce.Test.Offers, only: [discount: 3, price: 3]

  import MishkaCommerce.Test.Pay,
    only: [bought: 3, by_hand?: 0, connected: 3, payments: 1, worked: 1]

  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Stock, only: [assert_stock: 3, stocked: 3]
  import MishkaCommerce.Test.World

  alias MishkaCommerce.{Amount, Buyers}
  alias MishkaCommerce.Offers.DiscountUse
  alias MishkaCommerce.Orders.{Flow, Order, Placing}
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Test.{AtOnce, Orders, Provider, Shop}

  defp shop, do: world() |> store(:kiln) |> person(:owner)

  defp mug(world, more \\ %{}) do
    %{id: id, product_id: product} = variant(world, :mug)
    costs = %{quantity: 1, unit_minor: 5000, total_minor: 5000}

    %{reference: "line", name: "Mug", product_id: product, variant_id: id}
    |> Map.merge(costs)
    |> Map.merge(more)
  end

  defp cancels(world, order),
    do: MishkaCommerce.cancel_order(order, %{end_reason: "Changed mind"}, as(world))

  test "six test orders at once have six numbers of their own, and take none of the others" do
    AtOnce.committed(fn ->
      world = Shop.shop(world(), :kiln, mode: :test)
      Orders.real(world)
      bank = Provider.start()

      ids =
        for _n <- 1..6 do
          checkout = Shop.opened(world, %{snapshot: bought(5000, "USD", %{})})
          Provider.pay(bank, checkout.checkout_id)
        end

      AtOnce.run(6, fn n -> Provider.tell(world, bank, Enum.at(ids, n - 1)) end)
      Shop.drives(world)

      orders = MishkaCommerce.list_orders!(as(world))
      assert Enum.all?(orders, & &1.test)

      assert ~w(T0001 T0002 T0003 T0004 T0005 T0006) ==
               orders |> Enum.map(&(&1.number |> String.split("-") |> List.last())) |> Enum.sort()

      assert profile(world).last_order_number == 1000
    end)
  end

  for {name, held, way, who} <- [
        {"the provider's word", false, "stripe:card", :word},
        {"money that is only held on the card", true, "stripe:card", :word},
        {"a transfer a person marks as arrived", false, "offline:bank_transfer", :mark},
        {"the buyer who comes back, and the job", false, "stripe:card", :buyer}
      ],
      by_hand?() or who != :mark do
    test "a cancel and #{name}, at once, leave no money on a cancelled order" do
      AtOnce.committed(fn ->
        shop = Shop.shop()
        shop = if by_hand?(), do: connected(shop, "offline", mode: :live), else: shop
        world = shop |> live(:mug) |> stocked(:mug, 3)
        Orders.real(world)
        setting(world, "commerce.pay.capture_when_sent", unquote(held))
        bank = Provider.start()
        {order, comes} = waiting(world, bank, unquote(way), unquote(who))

        AtOnce.run(4, fn
          1 -> comes.()
          2 -> cancels(world, order)
          3 -> cancels(world, order)
          _job -> Shop.drives(world)
        end)

        Shop.drives(world)
        Shop.drives(world)
        assert [payment] = payments(world)
        assert_one_way(world, now(world, order), payment)
      end)
    end
  end

  defp waiting(world, _bank, "offline:" <> _ = way, :mark) do
    Shop.opened(world, %{way: way, snapshot: snapshot(world, lines: [mug(world)])})
    worked(world)
    Shop.drives(world)
    [order] = MishkaCommerce.list_orders!(as(world))
    [payment] = payments(world)
    {order, fn -> Ash.update!(payment, %{}, [action: :mark_paid] ++ as(world)) end}
  end

  defp waiting(world, bank, way, who) do
    order = world |> sold(:sale, paid: false, lines: [mug(world)]) |> thing(:sale)
    {:ok, %{checkout: checkout}} = Shop.rest(world, %{id: order.id, total: Shop.usd(5000)}, way)
    id = Provider.pay(bank, checkout.checkout_id)
    {order, fn -> comes(who, world, bank, checkout, id) end}
  end

  defp comes(:word, world, bank, _checkout, id), do: Provider.tell(world, bank, id)

  defp comes(:buyer, _world, _bank, checkout, _id) do
    {:ok, now} = Pay.refresh(checkout)
    Pay.place_order(now)
  end

  defp assert_one_way(world, %{state: :ended, id: id} = order, payment) do
    assert order.paid_minor == 0
    assert order.payment_state in [:awaiting, :failed]
    assert %{order_id: nil, needs: :order_ended, late_order_id: ^id} = payment
    assert [%{id: waits}] = Shop.needs_you(world)
    assert waits == payment.id
    assert_stock(world, :mug, on_shelf: 3, held: 0, to_sell: 3)
  end

  defp assert_one_way(world, %{state: :open, id: id} = order, payment) do
    assert order.payment_state in [:paid, :held]
    assert %{order_id: ^id, needs: nil, late_order_id: nil} = payment
    assert Shop.needs_you(world) == []
    assert_stock(world, :mug, on_shelf: 3, held: 1, to_sell: 2)
  end

  test "two cancels at once free the stock, the discount and the credit once" do
    AtOnce.committed(fn ->
      world =
        shop()
        |> live(:mug)
        |> stocked(:mug, 3)
        |> customer(:mara, email: "mara@example.com")
        |> credit(:mara, 1000)
        |> discount(:spring, code: "SPRING")

      applied = price(world, "SPRING", by: :mara, cart: [costs: "50", delivery: "0"])

      world =
        sold(world, :sale,
          paid: false,
          lines: [mug(world, %{discount_minor: 500, total_minor: 4500})],
          customer_id: thing(world, :mara).id,
          discount_minor: 500,
          discounts: applied,
          credit_minor: 1000,
          total_minor: 3500
        )

      assert_stock(world, :mug, on_shelf: 3, held: 1, to_sell: 2)
      order = thing(world, :sale)
      answers = AtOnce.run(2, fn _n -> cancels(world, order) end)

      assert [_one] = for({:ok, ended} <- answers, do: ended)
      assert_stock(world, :mug, on_shelf: 3, held: 0, to_sell: 3)
      assert Amount.plain(Buyers.credit(thing(world, :mara))) == "10.00"
      assert MishkaCommerce.get_discount!(thing(world, :spring).id, as(world)).uses_count == 0
      uses = Ash.read!(DiscountUse, tenant: site_id(world), authorize?: false)
      assert [%{returned_at: %DateTime{}}] = uses
      assert [_once] = world |> history(:sale) |> Enum.filter(&(&1.kind == :cancelled))
      assert %Order{state: :ended} = now(world, :sale)
    end)
  end

  test "six orders at once have six numbers in a row" do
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
      assert Amount.plain(Buyers.credit(thing(world, :mara))) == "10.00"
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
