# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.MovesTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers, only: [account: 2, account: 3, customer: 3, signs_in: 2]
  import MishkaCommerce.Test.Sales

  alias MishkaCommerce.Buyers.{Customer, Merge}
  alias MishkaCommerce.{Events, Orders}

  setup do
    %{world: world() |> store(:kiln) |> person(:packer) |> sold(:mug)}
  end

  defp doing(world, what, fun),
    do: act(world, what, &fun.(thing(&1, :mug), as(&1)))

  test "a paid order goes step by step, each written once with who did it", %{world: world} do
    world =
      world
      |> hear(Events.order_step_done())
      |> assert_at(:mug, "paid")
      |> moves(:mug, "packed")
      |> assert_ok()
      |> assert_told(Events.order_step_done(), &assert(%{step: "packed", from: "paid"} = &1))
      |> moves(:mug, "packed")
      |> assert_ok()
      |> refute_told(Events.order_step_done())
      |> moves(:mug, "delivered")
      |> assert_refused(~r/next step/)
      |> moves(:mug, "shipped")
      |> moves(:mug, "delivered")
      |> assert_ok()

    assert %{state: :done, done_at: %DateTime{}} = now(world, :mug)
    me = person(world).id

    assert [:placed, :money, :step, :step, :step, :step] =
             Enum.map(history(world, :mug), & &1.kind)

    assert [{"paid", :money, nil}, {"packed", :person, ^me}, {"shipped", :person, ^me}, _last] =
             for(
               %{kind: :step} = event <- history(world, :mug),
               do: {event.step_key, event.by, event.actor_id}
             )
  end

  test "Undo takes the last step back, unless somebody moved it meanwhile", %{world: world} do
    back = fn world, from ->
      doing(world, "takes #{from} back", &MishkaCommerce.step_order_back(&1, from, &2))
    end

    world
    |> moves(:mug, "packed")
    |> moves(:mug, "shipped")
    |> back.("packed")
    |> assert_refused(~r/meanwhile/)
    |> back.("shipped")
    |> assert_ok()
    |> assert_at(:mug, "packed")
    |> back.("packed")
    |> back.("paid")
    |> assert_refused(~r/money/)
    |> assert_at(:mug, "paid")
  end

  test "a question that refuses keeps the order, and so does one that raises", %{world: world} do
    world
    |> answer(Events.order_before_step(), fn _asked -> {:refuse, "The shop is closed."} end)
    |> moves(:mug, "packed")
    |> assert_refused("The shop is closed.")
    |> answer(Events.order_before_step(), fn _asked -> raise "broken" end)
    |> moves(:mug, "packed")
    |> assert_refused()
    |> assert_at(:mug, "paid")
  end

  test "an order on hold stays until it is released", %{world: world} do
    world
    |> doing("holds it", &MishkaCommerce.hold_order(&1, "Card risk", &2))
    |> assert_ok()
    |> moves(:mug, "packed")
    |> assert_refused(~r/on hold/)
    |> doing("releases it", &MishkaCommerce.release_order/2)
    |> assert_ok()
    |> moves(:mug, "packed")
    |> assert_ok()
  end

  test "changing an order asks first: a refusal and a failure both stop it", %{world: world} do
    for {name, answer} <- [
          refuses: fn _asked -> {:refuse, "No."} end,
          raises: fn _asked -> raise "no" end
        ] do
      world
      |> answer(Events.order_before_change(), answer)
      |> doing("holds it, a plugin #{name}", &MishkaCommerce.hold_order(&1, "Risk", &2))
      |> assert_refused()
    end

    assert now(world, :mug).state == :open
  end

  test "an order that holds the buyer's money is not cancelled", %{world: world} do
    world
    |> person(:owner)
    |> doing("cancels it", &MishkaCommerce.cancel_order(&1, %{end_reason: "Changed mind"}, &2))
    |> assert_refused(~r/money back/)
    |> sold(:cup, paid: false)
    |> act(
      "cancels it",
      &MishkaCommerce.cancel_order(thing(&1, :cup), %{end_reason: "Never paid"}, as(&1))
    )
    |> assert_ok()
    |> act("packs it", &MishkaCommerce.move_order(now(&1, :cup), "packed", as(&1)))
    |> assert_refused(~r/canceled/)
  end

  test "one paid while it was on hold goes to Paid as it is released", %{world: world} do
    world =
      world
      |> sold(:cup, paid: false)
      |> act("holds it", &MishkaCommerce.hold_order(thing(&1, :cup), "Risk", as(&1)))

    pay(world, thing(world, :cup))
    assert %{payment_state: :paid, step_key: "placed"} = now(world, :cup)

    world
    |> act("releases it", &MishkaCommerce.release_order(thing(&1, :cup), as(&1)))
    |> assert_ok()
    |> assert_at(:cup, "paid")
  end

  test "a part of the money ships nothing, until somebody who works on payments says so", %{
    world: world
  } do
    goes_on = fn world, more ->
      act(world, "lets it go on", &MishkaCommerce.let_order_go_on(thing(&1, :cup), more, as(&1)))
    end

    world = sold(world, :cup, paid: false)
    pay(world, thing(world, :cup), "0.01")
    order = Ash.load!(now(world, :cup), :missing, authorize?: false)
    assert %{payment_state: :part_paid, step_key: "placed", missing: "49.99"} = plain(order)

    world =
      world
      |> moves(:cup, "packed")
      |> assert_refused(~r/is not paid yet/)
      |> goes_on.(%{why: "I know them"})
      |> assert_forbidden()
      |> person(:cashier, for(area <- ~w(order payment), do: "admin:dashboard:commerce:" <> area))
      |> goes_on.(%{why: "She pays the rest on Friday"})
      |> assert_ok()
      |> assert_at(:cup, "paid")

    me = person(world).id

    assert [%{by: :person, actor_id: ^me, words: "She pays" <> _, facts: facts}] =
             Enum.filter(history(world, :cup), &(&1.kind == :goes_on_unpaid))

    assert %{"missing" => %{"amount" => "49.99"}, "paid" => %{"amount" => "0.01"}} = facts
    world |> person(:packer) |> moves(:cup, "packed") |> assert_ok()
  end

  test "an order that is paid, or not at all, is not one to let go on", %{world: world} do
    world = world |> person(:owner) |> sold(:cup, paid: false)

    for name <- [:mug, :cup] do
      world
      |> act("lets it go on", &MishkaCommerce.let_order_go_on(thing(&1, name), as(&1)))
      |> assert_refused(~r/a part is paid/)
    end
  end

  test "each thing done to an order has its own permission", %{world: world} do
    all = [
      order_move: &MishkaCommerce.move_order(now(&1, :mug), "packed", as(&1)),
      order_move: &MishkaCommerce.step_order_back(now(&1, :mug), "packed", as(&1)),
      order_move: &MishkaCommerce.hold_order(now(&1, :mug), "Risk", as(&1)),
      order_move: &MishkaCommerce.release_order(now(&1, :mug), as(&1)),
      order_place:
        &MishkaCommerce.place_order_by_hand(Ash.UUIDv7.generate(), snapshot(&1), as(&1)),
      order_cancel: &MishkaCommerce.cancel_order(now(&1, :cup), %{end_reason: "No"}, as(&1))
    ]

    world = sold(world, :cup, paid: false)
    areas = [:order, :order_move, :order_place, :order_cancel]

    for {area, does} <- all do
      names = for one <- areas, one != area, do: "admin:dashboard:commerce:#{one}"
      world |> person(:"not_#{area}", names) |> act("may not #{area}", does) |> assert_forbidden()

      holds = Enum.map([:order, area], &"admin:dashboard:commerce:#{&1}")
      world |> person(area, holds) |> act("may #{area}", does) |> assert_ok()
    end
  end

  test "a packer reads the address and moves, and makes and ends no order", %{world: world} do
    world = person(world, :packer)
    order = MishkaCommerce.get_order!(thing(world, :mug).id, as(world))
    assert %{"country" => "US"} = order.ship_to

    world
    |> moves(:mug, "packed")
    |> assert_ok()
    |> act(
      "makes one",
      &MishkaCommerce.place_order_by_hand(Ash.UUIDv7.generate(), snapshot(&1), as(&1))
    )
    |> assert_forbidden()
    |> act("ends one", &MishkaCommerce.cancel_order(thing(&1, :mug), %{end_reason: "No"}, as(&1)))
    |> assert_forbidden()
  end

  test "the courier passes steps, and says a thing twice without harm", %{world: world} do
    %{id: id} = thing(world, :mug)
    assert :ok = Orders.reached(id, "shipped", site_id(world))
    assert :ok = Orders.reached(id, "packed", site_id(world))
    assert_at(world, :mug, "shipped")

    assert [
             %{key: "placed"},
             %{key: "paid"},
             %{key: "packed", at: nil},
             %{key: "shipped", at: %{}},
             %{at: nil}
           ] =
             Orders.progress(now(world, :mug))
  end

  test "who may not work on orders moves none, and another store sees none", %{world: world} do
    world
    |> person(:nobody)
    |> moves(:mug, "packed")
    |> assert_forbidden()

    other = world |> store(:matcha) |> person(:owner)
    assert MishkaCommerce.list_orders!(as(other)) == []
  end

  test "a buyer reads their own order without the words of the staff, and nobody else's",
       context do
    world = person(context.world, :owner)
    world = world |> account(:mara, email: "mara@example.com") |> signs_in(:mara) |> assert_ok()
    mara = person(world)

    world =
      world
      |> person(:owner)
      |> sold(:hers, customer_id: thing(world, :mara).id)
      |> sold(:strangers, ship_to: %{country: "DE", line1: "1 Hidden Lane"})

    held = thing(world, :hers)
    {:ok, _held} = MishkaCommerce.hold_order(held, "Looks odd", as(world))
    strangers = now(world, :strangers)
    assert {strangers.named, held.named} == {false, true}
    assert strangers.customer_id == held.customer_id

    world = account(world, :mara)
    assert person(world).id == mara.id
    assert {:error, _not_hers} = MishkaCommerce.my_order(strangers.number, as(world))
    assert MishkaCommerce.my_order_lines!(strangers.id, as(world)) == []

    assert {:ok, %{hold_reason: hidden}} = MishkaCommerce.my_order(held.number, as(world))
    assert %Ash.ForbiddenField{} = hidden
    assert {:ok, %{results: [%{number: number}]}} = mine(world)
    assert number == held.number
    assert [%{name: "Mug"}] = MishkaCommerce.my_order_lines!(held.id, as(world))

    stranger = world |> account(:tom) |> signs_in(:tom)
    assert {:error, _not_theirs} = MishkaCommerce.my_order(held.number, as(stranger))
    assert {:ok, %{results: []}} = mine(stranger)
    assert MishkaCommerce.my_order_lines!(held.id, as(stranger)) == []

    visitor = [tenant: site_id(world), actor: nil]
    assert {:error, _nobody} = MishkaCommerce.my_order(held.number, visitor)
    assert MishkaCommerce.list_orders(visitor) == {:ok, []}
  end

  defp mine(world), do: MishkaCommerce.my_orders([page: [limit: 5]] ++ as(world))

  test "a merge moves the orders to the customer who stays", %{world: world} do
    world = world |> person(:owner) |> customer(:kept, email: "kept@example.com")
    %{customer_id: old} = thing(world, :mug)
    kept = thing(world, :kept)

    assert %{key: :orders, count: 1} =
             Customer
             |> Ash.get!(old, tenant: site_id(world), authorize?: false)
             |> Merge.moves(as(world))
             |> List.last()

    assert {:ok, _merged} = MishkaCommerce.merge_customer(kept, old, %{}, as(world))
    assert now(world, :mug).customer_id == kept.id
  end

  test "a note is kept with who wrote it", %{world: world} do
    world =
      act(world, "notes", &MishkaCommerce.note_on_order(thing(&1, :mug).id, "Rang twice", as(&1)))

    assert_ok(world)
    assert %{kind: :note, words: "Rang twice", by: :person} = List.last(history(world, :mug))
  end

  test "the amounts of an order add up in the table too", %{world: world} do
    assert_raise Ash.Error.Invalid, fn ->
      Ash.Seed.update!(thing(world, :mug), %{total: Money.new(:USD, "0.01")})
    end

    assert %{total: "50.00"} = plain(now(world, :mug))
  end

  test "every amount of an order is in one currency", %{world: world} do
    for {name, amount} <- [credit: 0, paid: 50, refunded: 0] do
      assert_raise Ash.Error.Invalid, ~r/one currency/, fn ->
        Ash.Seed.update!(thing(world, :mug), %{name => Money.new(:EUR, amount)})
      end
    end

    [line] = now(world, :mug).lines

    assert_raise Ash.Error.Invalid, ~r/one currency/, fn ->
      Ash.Seed.update!(line, %{tax: Money.new(:EUR, 0)})
    end
  end
end
