# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.AtOnceTest do
  # No sandbox: each buyer has a connection of their own, and what they do is committed.
  use ExUnit.Case, async: false

  import MishkaCommerce.Test.Buyers
  import MishkaCommerce.Test.Offers
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Offers.{DiscountUse, MoreCodes}
  alias MishkaCommerce.Test.AtOnce

  @buyers 8

  # A shop with eight buyers who have all seen the same price before anybody orders.
  defp ready(facts) do
    world = world() |> store(:kiln) |> person(:owner) |> discount(:spring, facts)
    Enum.reduce(1..@buyers, world, &customer(&2, :"buyer#{&1}"))
  end

  defp buyer(world, n), do: thing(world, :"buyer#{n}")
  defp done(answers), do: Enum.count(answers, &match?({:ok, _order}, &1))
  defp counted(world), do: thing(again(world, :spring), :spring).uses_count

  defp kept(world) do
    DiscountUse
    |> Ash.read!(tenant: site_id(world), authorize?: false)
    |> Enum.count(&is_nil(&1.returned_at))
  end

  test "eight buyers and a limit of three: three orders have it" do
    AtOnce.committed(fn ->
      world = ready(code: "ATONCE", limit_total: 3)
      applied = price(world, "ATONCE")

      answers = AtOnce.run(@buyers, &order(applied, buyer(world, &1), cart(world)))

      assert done(answers) == 3
      assert {counted(world), kept(world)} == {3, 3}
    end)
  end

  test "eight buyers and one single code: it works once" do
    AtOnce.committed(fn ->
      world = ready([])
      spring = thing(world, :spring)
      MishkaCommerce.make_discount_codes!(spring, 1, %{prefix: "ONE"}, as(world))
      [%{code: code}] = MishkaCommerce.discount_codes!(spring.id, as(world))
      applied = price(world, code)

      answers = AtOnce.run(@buyers, &order(applied, buyer(world, &1), cart(world)))

      assert done(answers) == 1
      assert {counted(world), kept(world)} == {1, 1}
    end)
  end

  test "an order goes through between two batches of the codes a job makes" do
    AtOnce.committed(fn ->
      world = ready(code: "MEANWHILE")
      spring = thing(world, :spring)
      MishkaCommerce.make_discount_codes!(spring, 1, %{prefix: "MANY"}, as(world))
      Ash.Seed.update!(spring, %{codes_waiting: 1_000})
      applied = price(world, "MEANWHILE")

      orders = fn _event, %{count: 500}, _store, test ->
        [answer] = AtOnce.run(1, fn _n -> order(applied, buyer(world, 1), cart(world)) end)
        send(test, {:meanwhile, answer})
      end

      event = [:mishka_cms, :commerce_offers, :codes]
      :telemetry.attach(event, event, orders, self())
      on_exit(fn -> :telemetry.detach(event) end)

      assert MoreCodes.make(spring, person(world).id) == :ok
      assert_received {:meanwhile, {:ok, _order}}
      assert counted(world) >= 1
      assert thing(again(world, :spring), :spring).batch_count == 1_001
    end)
  end

  test "one buyer with eight carts open uses a once-for-each-buyer code once" do
    AtOnce.committed(fn ->
      world = ready(code: "ONCEEACH", once_per_customer: true)
      applied = price(world, "ONCEEACH")

      answers = AtOnce.run(@buyers, fn _n -> order(applied, buyer(world, 1), cart(world)) end)

      assert done(answers) == 1
      assert {counted(world), kept(world)} == {1, 1}
    end)
  end

  test "one buyer places eight first orders at once: one is the first" do
    AtOnce.committed(fn ->
      world = ready(code: "FIRSTONE", first_order_only: true)
      applied = price(world, "FIRSTONE")

      answers = AtOnce.run(@buyers, fn _n -> order(applied, buyer(world, 1), cart(world)) end)

      assert done(answers) == 1
      assert {counted(world), kept(world)} == {1, 1}
    end)
  end

  test "wrong codes at once are each a try, and the right one is not told after the tenth" do
    AtOnce.committed(fn ->
      world = ready(code: "HIDDEN")
      me = "visitor-#{System.unique_integer()}"

      for n <- 1..7, do: price(world, "BEFORE#{n}", visitor: me)

      answers =
        AtOnce.run(@buyers, fn n -> price(world, "GUESS#{n}", visitor: me).why_not.reason end)

      assert Enum.frequencies(answers) == %{unknown: 3, slow_down: 5}
      assert price(world, "HIDDEN", visitor: me).why_not.reason == :slow_down
      assert Amount.plain(price(world, "HIDDEN").off) == "4.80"
    end)
  end

  test "an account that guesses from a new cookie each time, at once, has ten in all" do
    AtOnce.committed(fn ->
      world = [code: "HIDDEN"] |> ready() |> account(:ana) |> signs_in(:account)
      ana = [by: :account, user: person(world)]
      for n <- 1..7, do: price(world, "BEFORE#{n}", ana)

      answers = AtOnce.run(@buyers, fn n -> price(world, "GUESS#{n}", ana).why_not.reason end)
      assert Enum.frequencies(answers) == %{unknown: 3, slow_down: 5}
    end)
  end

  test "a cart that is changed while eight tabs order it: no order has the old price" do
    AtOnce.committed(fn ->
      world = ready(code: "TWOTABS")
      applied = price(world, "TWOTABS")
      more = cart(world, lines: [%{id: "line", unit: "24.00", quantity: 2}])

      answers =
        AtOnce.run(@buyers, fn n ->
          order(applied, buyer(world, n), if(rem(n, 2) == 0, do: more, else: cart(world)))
        end)

      assert done(answers) == 4
      assert {counted(world), kept(world)} == {4, 4}
    end)
  end

  test "orders with the same two discounts never wait for each other in a ring" do
    AtOnce.committed(fn ->
      world =
        [code: "TWOAND", together: :any]
        |> ready()
        |> discount(:auto, automatic: true, code: nil, percent: 5, together: :any)

      applied = price(world, "TWOAND")
      assert length(applied.parts) == 2
      turned = %{applied | parts: Enum.reverse(applied.parts)}

      answers =
        AtOnce.run(@buyers, fn n ->
          order(if(rem(n, 2) == 0, do: applied, else: turned), buyer(world, n), cart(world))
        end)

      assert done(answers) == @buyers
      assert {counted(world), kept(world)} == {@buyers, 2 * @buyers}
    end)
  end

  test "an order cancelled eight times at once gives its use back once" do
    AtOnce.committed(fn ->
      world = [code: "GIVEBACK"] |> ready() |> buys(:one, "GIVEBACK", by: :buyer1)
      world = buys(world, :two, "GIVEBACK", by: :buyer2)
      id = thing(world, :one).id

      answers = AtOnce.run(@buyers, fn _n -> cancel(id, site_id(world)) end)

      assert Enum.sum_by(answers, &elem(&1, 1)) == 1
      assert {counted(world), kept(world)} == {1, 1}
    end)
  end

  test "a pause and orders at once: every order that has the discount came before the pause" do
    AtOnce.committed(fn ->
      world = ready(code: "PAUSED")
      applied = price(world, "PAUSED")

      answers =
        AtOnce.run(@buyers, fn
          1 -> MishkaCommerce.pause_discount(thing(world, :spring), as(world))
          n -> order(applied, buyer(world, n), cart(world))
        end)

      orders = answers |> tl() |> done()
      assert {:ok, _paused} = hd(answers)
      assert {counted(world), kept(world)} == {orders, orders}
      assert {:refuse, _sentence} = order(applied, buyer(world, 1), cart(world))
    end)
  end
end
