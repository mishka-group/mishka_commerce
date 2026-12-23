# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.PlacingTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers, only: [credit: 3, customer: 2, known: 2]
  import MishkaCommerce.Test.Catalogue, only: [live: 2, save: 3, variant: 2]
  import MishkaCommerce.Test.Delivery, only: [near: 1, offers: 1, offers: 2]
  import MishkaCommerce.Test.Offers, only: [code: 0, discount: 3]
  import MishkaCommerce.Test.Pay, only: [bought: 3]
  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Shop, except: [orders: 1, paid: 3]
  import MishkaCommerce.Test.Stock, only: [assert_stock: 3, place: 2, stocked: 3, stocked: 4]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.{Areas, Events, Offers, Pay}
  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Delivery.Answer
  alias MishkaCommerce.Delivery.Helpers.WholeNumbers
  alias MishkaCommerce.Orders.{Order, Placing}
  alias MishkaCommerce.Stock.Levels
  alias MishkaCommerce.Test.{Orders, Provider, Shop}

  @buyer %{email: "mara@example.com", customer_name: "Mara Lind"}

  setup do
    world = shop()
    Orders.real(world)
    %{world: world, bank: Provider.start()}
  end

  defp orders(world),
    do: Order |> Ash.Query.load(:lines) |> Ash.read!(tenant: site_id(world), authorize?: false)

  defp mugs(world, quantity, more \\ %{}) do
    %{id: id, product_id: product} = variant(world, :mug)
    costs = 2500 * quantity

    line = %{
      reference: "one",
      product_id: product,
      variant_id: id,
      name: "Mug",
      quantity: quantity,
      unit_minor: 2500,
      total_minor: costs
    }

    bought(costs, "USD", Map.merge(@buyer, Map.merge(%{lines: [line]}, more)))
  end

  defp buys(world, snapshot),
    do: opened(world, %{costs: snapshot.total_minor, snapshot: snapshot})

  defp paid(world, bank, checkout) do
    %{provider_id: id} = Shop.paid(world, bank, checkout)
    drives(world)
    row(world, id)
  end

  test "the shop itself writes the orders" do
    assert Areas.placing() == [Orders]
    assert MishkaCommerce.Orders.Area.placing() == [Placing]
  end

  test "a paid payment has its order, with everything that was true", %{world: world, bank: bank} do
    world =
      world
      |> live(:mug)
      |> stocked(:mug, 5)
      |> listen()
      |> hear(Events.order_placed())
      |> hear(Events.order_paid())

    address = %{name: "Mara Lind", line1: "14 Clay Street", country: "SE"}
    delivery = %{key: "rate:1", name: "By post", takes: "3 to 5 days", zone_name: "Nordics"}

    checkout =
      buys(world, mugs(world, 2, %{language: "sv", ship_to: address, delivery: delivery}))

    payment = paid(world, bank, checkout)
    assert [order] = orders(world)
    assert payment.order_id == order.id
    assert payment.needs == nil

    assert %{
             total_minor: 5000,
             paid_minor: 5000,
             payment_state: :paid,
             step_key: "paid",
             state: :open,
             currency: "USD",
             language: "sv",
             channel: :checkout,
             test: false,
             customer_name: "Mara Lind",
             ship_to: %{"line1" => "14 Clay Street"},
             delivery: %{"name" => "By post", "takes" => "3 to 5 days", "zone_name" => "Nordics"}
           } = order

    assert order.number == profile(world).order_prefix <> "-1001"
    assert [%{name: "Mug", quantity: 2, unit_minor: 2500, total_minor: 5000}] = order.lines
    assert order.customer_id
    assert_stock(world, :mug, on_shelf: 5, held: 2, to_sell: 3)

    world
    |> assert_told(Events.order_placed(), fn %{order: told} ->
      assert %{payment_state: :paid, paid_minor: 5000, number: number} = told
      assert {told.id, number} == {order.id, order.number}
    end)
    |> assert_told(Events.order_paid(), &assert(&1.order.number == order.number))
    |> assert_announced("orders", :created)
  end

  test "an order holds its units where they lie, and frees them there", %{world: world} do
    world = world |> live(:mug) |> stocked(:mug, 1) |> place(:storeroom)
    stocked(world, :mug, 5, at: :storeroom)
    id = Ash.UUIDv7.generate()
    MishkaCommerce.place_order_by_hand!(id, mugs(world, 3), as(world))
    assert held(world) == %{shop: 1, storeroom: 2}
    [order] = orders(world)
    MishkaCommerce.cancel_order!(order, %{end_reason: "Changed mind"}, as(world))
    assert held(world) == %{shop: 0, storeroom: 0}
  end

  defp held(world) do
    storeroom = thing(world, :storeroom).id
    %{id: id} = variant(world, :mug)

    for level <- Levels.read([id], site_id(world))[id],
        into: %{},
        do: {if(level.location_id == storeroom, do: :storeroom, else: :shop), level.held}
  end

  test "what a plugin and a log are told has nothing of the buyer", %{world: world, bank: bank} do
    world = world |> live(:mug) |> stocked(:mug, 5)
    test = self()

    answer(world, Events.order_before_place(), fn asked ->
      send(test, {:asked, asked})
      :ok
    end)

    paid(world, bank, buys(world, mugs(world, 1, %{ship_to: %{name: "Mara", country: "SE"}})))
    assert_received {:asked, %{order: facts}}
    assert facts.country == "SE"
    refute inspect(facts, limit: :infinity) =~ "ara"
  end

  test "the same money told again, the buyer who returns and the job give one order", context do
    %{world: world, bank: bank} = context
    world = world |> live(:mug) |> stocked(:mug, 5)
    checkout = buys(world, mugs(world, 1))
    payment = paid(world, bank, checkout)
    Provider.tell(world, bank, payment.provider_id)
    drives(world)
    assert :later = Pay.place_order(checkout)
    drives(world)
    assert [order] = orders(world)
    assert order.payment_state == :paid
    assert profile(world).last_order_number == 1001
    assert_stock(world, :mug, on_shelf: 5, held: 1, to_sell: 4)

    assert [:placed, :money, :step] =
             world |> thing(:sale, order) |> history(:sale) |> Enum.map(& &1.kind)
  end

  test "a change of the product changes no order", %{world: world, bank: bank} do
    world = world |> live(:mug) |> stocked(:mug, 5)
    paid(world, bank, buys(world, mugs(world, 1)))
    save(world, :mug, %{content: %{name: "Another name"}})
    assert [%{lines: [%{name: "Mug", unit_minor: 2500}]}] = orders(world)
  end

  test "an offer that waits for a postcode is nothing to pay for, once it is known it is", %{
    world: world
  } do
    world = near(world)
    line = %{reference: "one", name: "Mug", quantity: 1, unit_minor: 4_800, total_minor: 4_800}

    bought = fn offer, place ->
      offer
      |> Answer.to_snapshot()
      |> Map.merge(%{currency: "USD", lines: [line], items_minor: 4_800, total_minor: 5_300})
      |> Map.put(:ship_to, place)
      |> Snapshot.builder()
    end

    assert %{offers: [%{depends_on: :postcode} = waits]} = offers(world)
    assert {:error, [%{field: :delivery}]} = bought.(waits, %{country: "US"})

    home = %{country: "US", postcode: "97214"}
    assert %{offers: [%{depends_on: nil} = settled]} = offers(world, Map.to_list(home))
    assert {:ok, %{delivery: %{key: "local"}}} = bought.(settled, home)
  end

  describe "an order that cannot be made" do
    test "leaves the money with a person, who reads why", %{world: world, bank: bank} do
      world = world |> live(:mug) |> stocked(:mug, 1)
      checkout = buys(world, mugs(world, 2))
      payment = paid(world, bank, checkout)
      assert orders(world) == []
      assert [%{id: id}] = needs_you(world)
      assert id == payment.id
      assert profile(world).last_order_number == 1000
      assert_stock(world, :mug, on_shelf: 1, held: 0, to_sell: 1)

      assert {:error, sentence} = Pay.accept(row(world, payment.provider_id), as(world))
      assert sentence =~ "not enough"
      assert orders(world) == []

      stocked(world, :mug, 1)
      assert {:ok, %{order_id: order_id}} = Pay.accept(row(world, payment.provider_id), as(world))
      assert [%{id: ^order_id, payment_state: :paid}] = orders(world)
    end

    test "is one a plugin refuses, and one that raises", %{world: world, bank: bank} do
      world = world |> live(:mug) |> stocked(:mug, 5)
      answer(world, Events.order_before_place(), fn _asked -> {:refuse, "Not today."} end)
      payment = paid(world, bank, buys(world, mugs(world, 1)))
      assert orders(world) == []
      assert {:error, "Not today."} = Pay.accept(payment, as(world))
    end

    @tag :capture_log
    test "is one whose plugin fails", %{world: world, bank: bank} do
      world = world |> live(:mug) |> stocked(:mug, 5)
      answer(world, Events.order_before_place(), fn _asked -> raise "broken" end)
      paid(world, bank, buys(world, mugs(world, 1)))
      assert orders(world) == []
    end

    test "is one with a thing the store has no more", %{world: world, bank: bank} do
      gone = %{reference: "one", variant_id: Ash.UUID.generate(), name: "Bowl"}
      line = Map.merge(gone, %{quantity: 1, unit_minor: 2500, total_minor: 2500})

      payment =
        paid(world, bank, buys(world, bought(2500, "USD", Map.put(@buyer, :lines, [line]))))

      assert {:error, sentence} = Pay.accept(payment, as(world))
      assert sentence =~ "Bowl"
      assert orders(world) == []
    end
  end

  describe "a discount" do
    setup %{world: world} do
      code = code()

      world =
        world |> discount(:tenth, code: code, percent: 10, limit_total: 1) |> customer(:mara)

      %{world: world, code: code}
    end

    defp with_code(world, code, name) do
      {:ok, cart} =
        Offers.Cart.builder(%{
          currency: "USD",
          lines: [%{id: "one", unit: Amount.of("USD", 50), quantity: 1}],
          delivery: Amount.of("USD", 0)
        })

      applied =
        Offers.price(cart, site_id(world),
          code: code,
          customer: thing(world, :mara),
          orders_before: 0,
          visitor: Ash.UUID.generate(),
          address: nil
        )

      off = WholeNumbers.minor(applied.off)

      line = %{
        reference: "one",
        name: "Mug",
        quantity: 1,
        unit_minor: 5000,
        discount_minor: off,
        total_minor: 5000 - off
      }

      more = %{
        lines: [line],
        items_minor: 5000,
        discount_minor: off,
        email: "#{name}@example.com",
        discount_code: code,
        discounts: applied
      }

      buys(world, bought(line.total_minor, "USD", more))
    end

    test "is used once, by the order", %{world: world, bank: bank, code: code} do
      paid(world, bank, with_code(world, code, "mara"))

      assert [%{discount_minor: 500, total_minor: 4500, discount_code: ^code} = order] =
               orders(world)

      assert {:ok, {:ok, 1}} =
               Ash.transact(Order, fn -> Offers.give_back(order.id, site_id(world)) end)
    end

    test "that is over stops the second order until a person takes its money", context do
      %{world: world, bank: bank, code: code} = context
      [one, other] = for name <- ["mara", "tom"], do: with_code(world, code, name)
      paid(world, bank, one)
      late = paid(world, bank, other)
      assert [_first] = orders(world)
      assert late.needs == :no_order

      assert {:ok, %{order_id: id}} = Pay.accept(late, as(world))
      order = Enum.find(orders(world), &(&1.id == id))
      assert order.total_minor == 4500
      world = thing(world, :late, order)

      assert [%{kind: :placed, facts: %{"no_discount" => "" <> _}} | _more] =
               history(world, :late)
    end
  end

  test "store credit pays its part once", %{world: world, bank: bank} do
    world = world |> customer(:mara) |> credit(:mara, 1000)
    %{id: id} = thing(world, :mara)
    line = %{reference: "one", name: "Mug", quantity: 1, unit_minor: 5000, total_minor: 5000}
    more = %{lines: [line], items_minor: 5000, credit_minor: 1000, customer_id: id}
    paid(world, bank, buys(world, bought(4000, "USD", more)))
    assert [%{credit_minor: 1000, total_minor: 4000, customer_id: ^id}] = orders(world)
    assert Money.zero?(MishkaCommerce.Buyers.credit(known(world, :mara)))
  end

  test "a test order takes nothing and has a number of its own row", %{bank: bank} do
    world = shop(world(), :kiln, mode: :test) |> live(:mug) |> stocked(:mug, 5)
    Orders.real(world)
    paid(world, bank, buys(world, mugs(world, 1)))
    assert [%{test: true, customer_id: nil} = order] = orders(world)
    assert order.number == profile(world).order_prefix <> "-T0001"
    assert profile(world).last_order_number == 1000
    assert_stock(world, :mug, on_shelf: 5, held: 0, to_sell: 5)
  end

  test "an order that costs nothing is paid as it is placed", %{world: world} do
    checkout = opened(world, %{costs: 0, way: nil})
    assert :done = Pay.place_order(checkout)
    assert [%{total_minor: 0, payment_state: :paid, step_key: "paid"}] = orders(world)
    assert :done = Pay.place_order(checkout)
    assert [_one] = orders(world)
  end

  test "money that goes back is counted, and told once", %{world: world, bank: bank} do
    world =
      world |> live(:mug) |> stocked(:mug, 5) |> listen() |> hear(Events.order_refunded())

    checkout = buys(world, mugs(world, 1))
    payment = paid(world, bank, checkout)
    {:ok, _refund} = Pay.refund(payment, usd(1000), reference: Ash.UUID.generate())
    Provider.tell(world, bank, payment.provider_id)
    drives(world)

    assert [%{payment_state: :partly_refunded, refunded_minor: 1000, paid_minor: 2500}] =
             orders(world)

    assert_told(world, Events.order_refunded(), &assert(&1.order.refunded_minor == 1000))
  end

  test "an order made by hand is one, however often it is asked for", %{world: world} do
    id = Ash.UUIDv7.generate()
    snapshot = bought(2500, "USD", @buyer)
    assert {:ok, one} = MishkaCommerce.place_order_by_hand(id, snapshot, as(world))
    assert {:ok, again} = MishkaCommerce.place_order_by_hand(id, snapshot, as(world))
    assert one.number == again.number
    assert %{channel: :admin, payment_state: :awaiting, step_key: "placed"} = one
    assert [%{by: :person, actor_id: actor}] = world |> thing(:sale, one) |> history(:sale)
    assert actor == person(world).id
  end

  test "an order in another currency than the store's is refused, and writes nothing", %{
    world: world
  } do
    snapshot = bought(2500, "EUR", @buyer)

    assert {:refuse, sentence} =
             Placing.by_hand(Ash.UUIDv7.generate(), snapshot, tenant: site_id(world))

    assert sentence =~ "USD" and sentence =~ "EUR"
    assert orders(world) == []
    assert profile(world).last_order_number == 1000
  end

  test "a thing that is not sent needs no delivery, and its line says so", %{world: world} do
    file = %{reference: "one", name: "Glaze book", quantity: 1, delivered: false}
    line = Map.merge(file, %{unit_minor: 2500, total_minor: 2500})
    more = Map.merge(@buyer, %{lines: [line], delivery: nil, ship_to: nil})
    id = Ash.UUIDv7.generate()
    MishkaCommerce.place_order_by_hand!(id, bought(2500, "USD", more), as(world))
    assert [%{delivery: nil, lines: [%{delivered: false}]}] = orders(world)
  end

  test "an order is counted once, with no word of the buyer", %{world: world} do
    event = [:mishka_cms, :commerce_orders, :placed]
    :ok = MishkaCommerce.Test.watch_telemetry([event], site_id(world))
    id = Ash.UUIDv7.generate()
    snapshot = bought(2500, "USD", @buyer)
    for _twice <- 1..2, do: MishkaCommerce.place_order_by_hand(id, snapshot, as(world))

    assert_received {:telemetry, ^event, %{count: 1, lines: 1}, about}
    assert about == %{site_id: site_id(world), order_id: id, channel: :admin, test: false}
    refute_received {:telemetry, ^event, _measurements, _about}
  end

  test "the amounts agree in yen and in dirhams too", %{world: world} do
    for {key, currency} <- [matcha: "JPY", dar: "AED"] do
      other = shop(world, key)
      Orders.real(other)
      assert store(other).profile.currency == currency
      snapshot = snapshot(other, minor: 1980, delivery_minor: 500, total_minor: 2480)

      assert {:ok, order} =
               MishkaCommerce.place_order_by_hand(Ash.UUIDv7.generate(), snapshot, as(other))

      assert order.total_minor == order.items_minor + order.delivery_minor
      assert order.currency == currency
    end
  end
end
