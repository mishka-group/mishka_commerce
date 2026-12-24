# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.OrderTest do
  @moduledoc "What a checkout and an order ask of the discounts: the price, the use, and the use given back."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers
  import MishkaCommerce.Test.Offers

  require Ash.Query

  alias MishkaCmsCore.Notify.Notification
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Offers
  alias MishkaCommerce.Offers.{DiscountUse, Figures, Guesses}
  alias MishkaCommerce.Test

  setup do
    %{world: world() |> store(:kiln) |> person(:owner) |> customer(:mara) |> customer(:finn)}
  end

  defp uses(world, name), do: thing(again(world, name), name).uses_count
  defp reason(applied), do: applied.why_not && applied.why_not.reason

  defp guessed(world, times, who \\ []) do
    for n <- 1..times do
      mine = Map.merge(%{visitor: "guesser-#{n}", account: nil, address: nil}, Map.new(who))
      world |> site_id() |> Guesses.limits(mine) |> Guesses.count()
      Guesses.watch(site_id(world))
    end
  end

  describe "the price" do
    test "is of the typed code, however it is typed, and writes nothing", %{world: world} do
      world = discount(world, :spring, code: "SPRING10")
      assert Amount.plain(price(world, " spring10 ").off) == "4.80"
      assert Amount.plain(price(world, nil).off) == "0.00"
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
        |> discount(:big_carts, automatic: true, code: nil, percent: 50, cart_from: "999.00")

      assert Amount.plain(price(world, nil).off) == "4.80"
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
      assert Amount.plain(price(world, "FIRST", by: :mara).off) == "4.80"
    end

    test "once is once for who is named, and once for who only typed the email", %{world: world} do
      world = discount(world, :once, code: "ONCE", once_per_customer: true)
      named = [by: :mara, named: true]

      world = world |> buys(:stranger, "ONCE", by: :mara) |> assert_ok()
      assert reason(price(world, "ONCE", by: :mara)) == :used_before
      assert reason(price(world, "ONCE", named)) == nil

      world = world |> buys(:hers, "ONCE", named) |> assert_ok()
      assert reason(price(world, "ONCE", named)) == :used_before

      world = cancels(world, :stranger)
      assert reason(price(world, "ONCE", by: :mara)) == nil
      assert reason(price(world, "ONCE", named)) == :used_before
    end

    test "an account that is signed in is named, and nobody else's account", %{world: world} do
      world = discount(world, :once, code: "ONCE", once_per_customer: true)
      world = world |> account(:ada) |> signs_in(:ada)
      ada = [by: :ada, user: person(world)]
      world = world |> buys(:hers, "ONCE", [named: true] ++ ada) |> assert_ok()

      assert reason(price(world, "ONCE", ada)) == :used_before
      assert reason(price(world, "ONCE", by: :ada)) == nil
      assert reason(price(world, "ONCE", by: :ada, user: %{id: Ash.UUID.generate()})) == nil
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

      assert Amount.plain(price(world, "SPRING10").total) == "43.20"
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
      assert Amount.plain(stopped.off) == "2.40"
      assert Amount.plain(price(world, "SPRING10", visitor: "another " <> me).off) == "4.80"
    end

    test "of one network is stopped after 100 wrong ones, and of a shared proxy is not", %{
      world: world
    } do
      world = discount(world, :spring, code: "SPRING10")

      for {near, far, first} <- [
            {"81.2.69.200", "81.2.70.1", "81.2.69.1"},
            {"2a02:db8:1:2::9", "2a02:db8:1:3::9", "2a02:db8:1:2::1"},
            {"::ffff:93.184.216.9", "93.184.217.9", "93.184.216.34"}
          ] do
        guessed(world, 99, address: first)
        assert reason(price(world, "GUESS", address: first)) == :unknown
        assert reason(price(world, "SPRING10", address: near)) == :slow_down
        assert Amount.plain(price(world, "SPRING10", address: far).off) == "4.80"
      end

      for shared <- ["10.0.0.7", "127.0.0.1", "172.20.0.2", "192.168.1.4", "fd00::1", "nonsense"] do
        who = %{visitor: "me", account: nil, address: shared}
        assert [{_key, 10, :visitor}] = Guesses.limits(site_id(world), who)
      end
    end

    test "that fills every count it can refuses nobody else a right code", %{world: world} do
      world =
        world
        |> discount(:spring, code: "SPRING10")
        |> account(:ana)
        |> signs_in(:account)

      ana = [by: :account, user: person(world)]
      kept = price(world, "SPRING10", address: "81.2.69.200").code_id

      for net <- ["81.2.1.7", "81.2.2.7", "81.2.69.7"], do: guessed(world, 110, address: net)
      guessed(world, 20, visitor: "one cookie")

      guest = price(world, "SPRING10", by: :mara, address: "151.101.1.1")
      assert Amount.plain(guest.off) == "4.80"
      assert {:ok, _order} = order(guest, thing(world, :mara), cart(world))

      signed_in = price(world, "SPRING10", [address: "81.2.69.200"] ++ ana)
      assert Amount.plain(signed_in.off) == "4.80"
      assert {:ok, _order} = order(signed_in, thing(world, :account), cart(world))

      assert Amount.plain(price(world, nil, code_id: kept, address: "81.2.69.200").off) == "4.80"
    end

    test "of many codes tells the sellers once, who may still sell", %{world: world} do
      world = discount(world, :spring, code: "SPRING10")
      seller = person(person(world, :seller, ["admin:dashboard:commerce:discount"]))
      packer = person(person(world, :packer))

      guessed(world, 198)
      price(world, "GUESS199")
      assert Guesses.waiting(seller) == nil
      price(world, "GUESS200")
      guessed(world, 30)
      told_at = Guesses.waiting(seller)
      assert told_at.time_zone == TimeZones.of(site_id(world))
      assert Guesses.waiting(packer) == nil

      told = Ash.Query.filter(Notification, type == "commerce:discount:guessed")
      assert Ash.count!(Ash.Query.filter(told, user_id == ^seller.id), authorize?: false) == 1
      MishkaCmsCore.Notify.mark_all_read(seller)
      assert Guesses.waiting(seller) == nil
    end

    test "with somebody's email typed, or with another account, is a stranger's", %{world: world} do
      world =
        world
        |> discount(:spring, code: "SPRING10")
        |> account(:ana)
        |> signs_in(:account)

      net = [address: "81.2.69.1"]
      guessed(world, 100, net)
      assert reason(price(world, "SPRING10", [by: :account] ++ net)) == :slow_down

      eve = person(account(world, :eve))
      ana = person(world)

      for claim <- [
            [by: :account, user: eve],
            [by: :mara, user: ana],
            [user: ana],
            [by: :account, user: %{id: nil}],
            [by: :account, placing: true]
          ],
          do: assert(reason(price(world, "SPRING10", claim ++ net)) == :slow_down)

      assert Amount.plain(price(world, "SPRING10", [by: :account, user: ana] ++ net).off) ==
               "4.80"
    end

    test "with an account has ten of the account, whatever the cookie", %{world: world} do
      world =
        world
        |> discount(:spring, code: "SPRING10")
        |> account(:ana)
        |> signs_in(:account)

      ana = [by: :account, user: person(world)]
      for _n <- 1..12, do: assert(Amount.plain(price(world, "SPRING10", ana).off) == "4.80")
      for n <- 1..10, do: assert(reason(price(world, "GUESS#{n}", ana)) == :unknown)
      assert reason(price(world, "SPRING10", ana)) == :slow_down
      assert Amount.plain(price(world, "SPRING10").off) == "4.80"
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

      for who <- [[], [visitor: "me"], [address: nil]] do
        assert_raise KeyError, fn ->
          Offers.price(cart, site_id(world), [code: "SPRING10"] ++ who)
        end
      end

      assert_raise KeyError, fn ->
        Offers.price(cart, site_id(world), customer: thing(world, :mara))
      end

      assert Amount.plain(Offers.price(cart, site_id(world)).off) == "0.00"
    end

    test "a right code is no guess", %{world: world} do
      world = discount(world, :spring, code: "SPRING10")
      me = "visitor-#{System.unique_integer()}"

      for _n <- 1..15,
          do: assert(Amount.plain(price(world, "SPRING10", visitor: me).off) == "4.80")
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
      assert [use] = order.uses

      assert Enum.map([use.amount, use.delivery, use.sales], &Amount.plain/1) == [
               "4.80",
               "0.00",
               "50.20"
             ]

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
      world = Test.Catalogue.draft(world, :lamp)
      product = thing(world, :lamp).id
      line = %{id: "line", unit: "48.00", quantity: 1}
      with_product = [lines: [Map.put(line, :product_id, product)]]

      world = discount(world, :spring, code: "SPRING10")
      mara = thing(world, :mara)
      priced = price(world, "SPRING10", by: :mara)

      change = fn facts ->
        MishkaCommerce.update_discount!(thing(again(world, :spring), :spring), facts, as(world))
      end

      yesterday = Date.add(TimeZones.today(site_id(world)), -1)

      change.(%{starts_on: Date.add(yesterday, -5), ends_on: yesterday})
      assert {:refuse, ended} = order(priced, mara, cart(world))
      assert ended == Offers.WhyNot.new(:ended).sentence

      change.(%{ends_on: nil, cart_from: Amount.of("USD", 50)})
      assert {:refuse, "Add " <> _more} = order(priced, mara, cart(world))

      change.(%{cart_from: Amount.of("USD", 0), product_ids: [product]})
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
        named: false,
        cart: cart(world),
        sales: Money.new(:USD, 0),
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

      changed =
        answer(world, @event, fn payload -> {:ok, %{payload | amount: Amount.of("USD", 1)}} end)

      assert Amount.plain(price(changed, "SPRING10").off) == "1.00"

      other = world() |> store(:kiln) |> discount(:spring, code: "SPRING10")
      refused = answer(other, @event, fn _payload -> {:refuse, "Not on Sundays."} end)
      applied = price(refused, "SPRING10")
      assert {Amount.plain(applied.off), applied.why_not.sentence} == {"0.00", "Not on Sundays."}
    end

    test "that raises refuses the discount, and the cart still has its price", %{world: world} do
      world = discount(world, :spring, code: "SPRING10")
      broken = answer(world, @event, fn _payload -> raise "SPRING10 of mara@example.com" end)
      applied = price(broken, "SPRING10")
      assert Amount.plain(applied.off) == "0.00"
      assert Amount.plain(applied.total) == "55.00"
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

    numbers = Figures.numbers(person(world))
    assert numbers.states.on == 2 and numbers.states.draft == 1
    assert numbers.uses == 2 and numbers.orders == 2
    assert Amount.plain(numbers.sales) == "98.20"
    assert Amount.plain(numbers.given) == "11.80"

    days = Figures.by_day(thing(world, :spring), actor: person(world))
    assert length(days) == 30
    assert List.last(days) == {TimeZones.today(site_id(world)), 1}

    spring =
      MishkaCommerce.get_discount!(
        thing(world, :spring).id,
        [load: [:month_uses, :month_sales, :month_given]] ++ as(world)
      )

    assert {spring.month_uses, Amount.plain(spring.month_sales), Amount.plain(spring.month_given)} ==
             {1, "50.20", "4.80"}
  end
end
