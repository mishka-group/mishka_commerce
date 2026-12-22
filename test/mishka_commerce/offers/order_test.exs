# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.OrderTest do
  @moduledoc "What a checkout and an order ask of the discounts: the price, the use, and the use given back."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers
  import MishkaCommerce.Test.Offers

  alias MishkaCommerce.Offers
  alias MishkaCommerce.Offers.DiscountUse

  setup do
    %{world: world() |> store(:kiln) |> person(:owner) |> customer(:mara) |> customer(:finn)}
  end

  defp uses(world, name), do: thing(again(world, name), name).uses_count
  defp reason(applied), do: applied.why_not && applied.why_not.reason

  describe "the price" do
    test "is of the typed code, however it is typed, and writes nothing", %{world: world} do
      world = discount(world, :spring, code: "SPRING10")
      assert price(world, " spring10 ").off_minor == 480
      assert price(world, nil).off_minor == 0
      assert price(world, "").why_not == nil
      assert reason(price(world, "SPRING99")) == :unknown
      assert uses(world, :spring) == 0
      assert Ash.read!(DiscountUse, tenant: site_id(world), authorize?: false) == []
    end

    test "has the automatic ones by themselves", %{world: world} do
      world =
        world
        |> discount(:ten, automatic: true, code: nil)
        |> discount(:draft, automatic: true, code: nil, percent: 90, start: :draft)
        |> discount(:big_carts, automatic: true, code: nil, percent: 50, cart_from_minor: 99_900)

      assert price(world, nil).off_minor == 480
    end

    test "another store's code is no code here", %{world: world} do
      world = world |> discount(:spring, code: "SPRING10") |> store(:matcha)
      assert reason(price(world, "SPRING10")) == :unknown
    end

    test "who the buyer is decides", %{world: world} do
      world =
        world
        |> discount(:once, code: "ONCE", once_per_customer: true)
        |> discount(:first, code: "FIRST", first_order_only: true)
        |> buys(:order, "ONCE", by: :mara)
        |> assert_ok()

      assert reason(price(world, "ONCE", by: :mara)) == :used_before
      assert reason(price(world, "ONCE", by: :finn)) == nil
      assert reason(price(world, "ONCE")) == nil
      assert reason(price(world, "FIRST", by: :mara, orders_before: 1)) == :not_first
      assert price(world, "FIRST", by: :mara).off_minor == 480
    end

    test "with the store's switch off, a cart with free delivery takes no code", %{world: world} do
      world =
        world
        |> discount(:spring, code: "SPRING10", together: :any)
        |> discount(:free,
          automatic: true,
          code: nil,
          kind: "free_delivery",
          together: :any,
          percent: nil
        )

      assert price(world, "SPRING10").total_minor == 4_320
      world = setting(world, Offers.with_free_delivery_key(), false)
      assert reason(price(world, "SPRING10")) == :free_delivery
    end

    test "costs a few reads, however many discounts there are", %{world: world} do
      world = discount(world, :spring, code: "SPRING10")
      few = fn world -> tap(world, &price(&1, "SPRING10", by: :mara)) end
      assert_queries(world, 6, few)

      many =
        Enum.reduce(1..8, world, fn n, world ->
          discount(world, :"auto#{n}", automatic: true, code: nil, once_per_customer: true)
        end)

      assert_queries(many, 8, few)
    end
  end

  describe "guessing" do
    test "is stopped after ten wrong codes, for that visitor alone", %{world: world} do
      world =
        world
        |> discount(:spring, code: "SPRING10")
        |> discount(:auto, automatic: true, code: nil, percent: 5)

      me = "visitor-#{System.unique_integer()}"
      for n <- 1..10, do: assert(reason(price(world, "GUESS#{n}", visitor: me)) == :unknown)

      stopped = price(world, "SPRING10", visitor: me)
      assert reason(stopped) == :slow_down
      assert stopped.off_minor == 240
      assert price(world, "SPRING10", visitor: "another " <> me).off_minor == 480
    end

    test "from new cookies stops at the store, and a right code is lost to nobody", %{
      world: world
    } do
      world =
        world
        |> discount(:spring, code: "SPRING10")
        |> account(:ana)
        |> signs_in(:account)

      kept = price(world, "SPRING10").code_id
      ana = [by: :account, user: person(world)]

      for n <- 1..200, do: assert(reason(price(world, "GUESS#{n}")) == :unknown)

      wrong = price(world, "GUESS201")
      right = price(world, "SPRING10")
      assert {reason(wrong), right.why_not} == {:guarded, wrong.why_not}
      assert {right.off_minor, right.code_id} == {0, nil}

      assert price(world, nil, code_id: kept).off_minor == 480
      assert price(world, "SPRING10", ana).off_minor == 480
      assert price(store(world, :matcha), "GUESS1").why_not.reason == :unknown
    end

    test "with somebody's email typed, or with another account, is a stranger's", %{world: world} do
      world =
        world
        |> discount(:spring, code: "SPRING10")
        |> account(:ana)
        |> signs_in(:account)
        |> account(:eve)

      for n <- 1..200, do: price(world, "GUESS#{n}", by: :account)

      assert reason(price(world, "SPRING10", by: :account)) == :guarded
      eve = person(world)
      assert reason(price(world, "SPRING10", by: :account, user: eve)) == :guarded
      assert reason(price(world, "SPRING10", by: :mara, user: eve)) == :guarded
      assert reason(price(world, "SPRING10", user: eve)) == :guarded
      assert reason(price(world, "SPRING10", by: :account, placing: true)) == :guarded
    end

    test "with an account has ten of the account, whatever the cookie", %{world: world} do
      world =
        world
        |> discount(:spring, code: "SPRING10")
        |> account(:ana)
        |> signs_in(:account)

      ana = [by: :account, user: person(world)]
      for _n <- 1..12, do: assert(price(world, "SPRING10", ana).off_minor == 480)
      for n <- 1..10, do: assert(reason(price(world, "GUESS#{n}", ana)) == :unknown)
      assert reason(price(world, "SPRING10", ana)) == :slow_down
      assert price(world, "SPRING10").off_minor == 480
    end

    test "a kept code is judged as a typed one, and a wrong one is not kept", %{world: world} do
      world =
        world
        |> discount(:first, code: "FIRST", first_order_only: true)
        |> discount(:draft, code: "NOTYET", start: :draft)

      kept = price(world, "FIRST").code_id
      assert reason(price(world, nil, code_id: kept, by: :mara, orders_before: 1)) == :not_first
      assert price(world, "FIRST", by: :mara, orders_before: 1).code_id == kept
      assert price(world, "NOTYET").code_id == nil
      assert reason(price(world, nil, code_id: Ash.UUID.generate())) == :unknown
      assert reason(price(store(world, :matcha), nil, code_id: kept)) == :unknown

      MishkaCommerce.pause_discount!(thing(world, :first), as(world))
      paused = price(world, nil, code_id: kept)

      assert {paused.why_not.sentence, paused.code_id} ==
               {Offers.WhyNot.new(:unknown).sentence, nil}
    end

    test "nobody forgets who types, or how many orders a customer has", %{world: world} do
      cart = cart(world)
      assert_raise KeyError, fn -> Offers.price(cart, site_id(world), code: "SPRING10") end

      assert_raise KeyError, fn ->
        Offers.price(cart, site_id(world), customer: thing(world, :mara))
      end

      assert Offers.price(cart, site_id(world)).off_minor == 0
    end

    test "a right code is no guess", %{world: world} do
      world = discount(world, :spring, code: "SPRING10")
      me = "visitor-#{System.unique_integer()}"
      for _n <- 1..15, do: assert(price(world, "SPRING10", visitor: me).off_minor == 480)
    end
  end

  describe "an order" do
    test "takes a use once, and a cancel gives it back once", %{world: world} do
      world =
        world
        |> discount(:spring, code: "SPRING10", limit_total: 1, once_per_customer: true)
        |> buys(:one, "SPRING10", by: :mara)
        |> assert_ok()

      order = thing(world, :one)
      assert [%{amount_minor: 480, delivery_minor: 0, sales_minor: 5_020}] = order.uses
      assert uses(world, :spring) == 1
      assert thing(again(world, :spring), :spring).state == :used_up

      {:ok, {:ok, again}} =
        Ash.transact(DiscountUse, fn ->
          Offers.take(order.applied, order, site_id(world))
        end)

      assert Enum.map(again, & &1.id) == Enum.map(order.uses, & &1.id)
      assert uses(world, :spring) == 1

      assert cancel(order.id, site_id(world)) == {:ok, 1}
      assert cancel(order.id, site_id(world)) == {:ok, 0}
      assert uses(world, :spring) == 0

      world |> buys(:two, "SPRING10", by: :mara) |> assert_ok()
    end

    test "is refused with a sentence when the discount changed since the price", %{world: world} do
      world = discount(world, :spring, code: "SPRING10", limit_total: 1)
      priced = price(world, "SPRING10", by: :mara)
      world = buys(world, :first, "SPRING10", by: :finn)

      assert {:refuse, sentence} = order(priced, thing(world, :mara), cart(world))
      assert sentence == Offers.WhyNot.new(:used_up).sentence

      other = world |> discount(:autumn, code: "AUTUMN")
      priced = price(other, "AUTUMN", by: :mara)
      MishkaCommerce.pause_discount!(thing(other, :autumn), as(other))
      assert {:refuse, sentence} = order(priced, thing(world, :mara), cart(world))
      assert sentence == Offers.WhyNot.new(:unknown).sentence
      assert uses(other, :autumn) == 0
    end

    test "judges every rule for whoever orders, not for whom it was priced", %{world: world} do
      world =
        world
        |> discount(:first, code: "FIRST", first_order_only: true)
        |> discount(:once, code: "ONCE", once_per_customer: true)
        |> segment(:studios, [{"tag", "has", "Studio"}])
        |> then(&discount(&1, :club, code: "CLUB", segment_id: thing(&1, :studios).id))
        |> buys(:before, "ONCE", by: :mara)
        |> assert_ok()

      studio = MishkaCommerce.tag_customer!(thing(world, :finn), "Studio", as(world))
      world = thing(world, :finn, studio)

      as_guest = &order(price(world, &1), thing(world, &2), cart(world))
      said = &{:refuse, Offers.WhyNot.new(&1).sentence}
      assert as_guest.("FIRST", :mara) == said.(:not_first)
      assert as_guest.("ONCE", :mara) == said.(:used_before)
      assert {:ok, _order} = as_guest.("FIRST", :finn)

      priced = price(world, "CLUB", by: :finn)
      assert order(priced, thing(world, :mara), cart(world)) == said.(:not_yours)
      MishkaCommerce.untag_customer!(studio, "Studio", as(world))
      assert order(priced, studio, cart(world)) == said.(:not_yours)
    end

    test "a customer who was merged after the price is the one who stayed", %{world: world} do
      world = world |> discount(:first, code: "FIRST", first_order_only: true)
      world = world |> discount(:ten, code: "TENTEN") |> buys(:before, "TENTEN", by: :mara)
      priced = price(world, "FIRST", by: :finn)
      finn = thing(world, :finn)
      MishkaCommerce.merge_customer!(thing(world, :mara), finn.id, as(world))

      assert order(priced, finn, cart(world)) == {:refuse, Offers.WhyNot.new(:not_first).sentence}
    end

    test "judges the days, the least, the products and the cart again", %{world: world} do
      product = Ash.UUID.generate()
      line = %{id: "line", unit_minor: 4_800, quantity: 1}
      with_product = [lines: [Map.put(line, :product_id, product)]]

      world = discount(world, :spring, code: "SPRING10")
      mara = thing(world, :mara)
      priced = price(world, "SPRING10", by: :mara)

      change = fn facts ->
        MishkaCommerce.update_discount!(thing(again(world, :spring), :spring), facts, as(world))
      end

      yesterday = Date.add(Offers.Days.today(site_id(world)), -1)

      change.(%{starts_on: Date.add(yesterday, -5), ends_on: yesterday})
      assert {:refuse, ended} = order(priced, mara, cart(world))
      assert ended == Offers.WhyNot.new(:ended).sentence

      change.(%{ends_on: nil, cart_from_minor: 5_000})
      assert {:refuse, "Add " <> _more} = order(priced, mara, cart(world))

      change.(%{cart_from_minor: 0, product_ids: [product]})
      assert {:refuse, fits} = order(priced, mara, cart(world))
      assert fits == Offers.WhyNot.new(:nothing_fits).sentence
      priced = price(world, "SPRING10", by: :mara, cart: with_product)
      assert {:ok, _order} = order(priced, mara, cart(world, with_product))
    end

    test "an automatic one that ended is named, and what goes together is asked again", %{
      world: world
    } do
      world =
        world
        |> discount(:auto, automatic: true, code: nil, percent: 5, together: :any)
        |> discount(:free,
          code: "FREE",
          kind: "free_delivery",
          percent: nil,
          together: :any
        )

      priced = price(world, "FREE", by: :mara)
      assert length(priced.parts) == 2
      mara = thing(world, :mara)

      alone = MishkaCommerce.update_discount!(thing(world, :free), %{together: :none}, as(world))
      assert {:refuse, _sentence} = order(priced, mara, cart(world))
      MishkaCommerce.update_discount!(alone, %{together: :any}, as(world))

      MishkaCommerce.pause_discount!(thing(world, :auto), as(world))
      assert {:refuse, sentence} = order(priced, mara, cart(world))
      assert sentence =~ "Auto" and sentence =~ "new total"
      assert {uses(world, :auto), uses(world, :free)} == {0, 0}
    end

    test "with one of many codes uses that code up, and counts as the one discount", %{
      world: world
    } do
      world = discount(world, :spring)
      spring = thing(world, :spring)
      MishkaCommerce.make_discount_codes!(spring, 2, %{prefix: "MAKERS"}, as(world))
      [one, two] = MishkaCommerce.discount_codes!(spring.id, as(world))

      world = world |> buys(:a, one.code, by: :mara) |> assert_ok()
      assert reason(price(world, one.code, by: :finn)) == :code_used

      world =
        world
        |> buys(:b, two.code, by: :finn)
        |> assert_ok()
        |> cancels(:a)

      assert reason(price(world, one.code, by: :finn)) == nil
      assert uses(world, :spring) == 1
    end

    test "outside a transaction is a mistake of the caller", %{world: world} do
      world = discount(world, :spring, code: "SPRING10")

      order = %{
        id: Ash.UUID.generate(),
        customer: thing(world, :mara),
        cart: cart(world),
        sales_minor: 0,
        orders_before: fn _ids -> 0 end
      }

      assert_raise ArgumentError, ~r/inside the transaction/, fn ->
        Offers.take(price(world, "SPRING10"), order, site_id(world))
      end

      assert_raise ArgumentError, fn -> Offers.give_back(order.id, site_id(world)) end
    end

    test "the use follows a customer who is merged, so once stays once", %{world: world} do
      world =
        world
        |> discount(:once, code: "ONCE", once_per_customer: true)
        |> buys(:order, "ONCE", by: :finn)
        |> act(
          "merges",
          &MishkaCommerce.merge_customer(thing(&1, :mara), thing(&1, :finn).id, as(&1)),
          keep: :mara
        )
        |> assert_ok()

      assert reason(price(world, "ONCE", by: :mara)) == :used_before

      assert [%{customer_id: id}] =
               Ash.read!(DiscountUse, tenant: site_id(world), authorize?: false)

      assert id == thing(world, :mara).id
    end
  end

  describe "the plugins" do
    @event "commerce:discount:before_apply"

    test "may change what comes off, or refuse it", %{world: world} do
      world = discount(world, :spring, code: "SPRING10")
      changed = answer(world, @event, fn payload -> {:ok, %{payload | amount_minor: 100}} end)
      assert price(changed, "SPRING10").off_minor == 100

      other = world() |> store(:kiln) |> discount(:spring, code: "SPRING10")
      refused = answer(other, @event, fn _payload -> {:refuse, "Not on Sundays."} end)
      applied = price(refused, "SPRING10")
      assert {applied.off_minor, applied.why_not.sentence} == {0, "Not on Sundays."}
    end

    test "that raises refuses the discount, and the cart still has its price", %{world: world} do
      world = discount(world, :spring, code: "SPRING10")
      broken = answer(world, @event, fn _payload -> raise "SPRING10 of mara@example.com" end)
      applied = price(broken, "SPRING10")
      assert applied.off_minor == 0
      assert applied.total_minor == 5_500
      assert reason(applied) == :refused
    end
  end

  test "the numbers count what was used, in the store's money", %{world: world} do
    world =
      world
      |> discount(:spring, code: "SPRING10")
      |> discount(:free, code: "FREE", kind: "free_delivery", percent: nil)
      |> discount(:draft, start: :draft)
      |> buys(:a, "SPRING10", by: :mara)
      |> buys(:b, "FREE", by: :mara)
      |> buys(:c, "SPRING10", by: :finn)
      |> cancels(:c)

    numbers = Offers.numbers(person(world))
    assert numbers.states.on == 2 and numbers.states.draft == 1
    assert numbers.uses == 2 and numbers.orders == 2
    assert numbers.sales.minor == 5_020 + 4_800
    assert numbers.given.minor == 480 + 700

    days = Offers.by_day(thing(world, :spring), actor: person(world))
    assert length(days) == 30
    assert List.last(days) == {Offers.Days.today(site_id(world)), 1}

    spring =
      MishkaCommerce.get_discount!(
        thing(world, :spring).id,
        [load: [:month_uses, :month_sales, :month_given]] ++ as(world)
      )

    assert {spring.month_uses, spring.month_sales, spring.month_given} == {1, 5_020, 480}
  end
end
