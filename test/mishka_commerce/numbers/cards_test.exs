# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.CardsTest do
  @moduledoc "What the cards of the Overview read beside the totals."

  use MishkaCommerce.Test.Case, async: false

  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Shop, except: [orders: 1, paid: 3]

  alias MishkaCommerce.Numbers.Cards
  alias MishkaCommerce.Storefront.{SearchTerm, VisitDay}
  alias MishkaCommerce.Test

  defp me(world), do: person(world)

  defp searched(row, opts),
    do: SearchTerm |> Ash.Changeset.for_create(:system_count, row, opts) |> Ash.create!()

  defp seen(row, opts),
    do: VisitDay |> Ash.Changeset.for_create(:system_count, row, opts) |> Ash.create!()

  test "where the orders stand is what the tabs of the orders list say" do
    world = shop() |> sold(:one) |> sold(:two) |> sold(:three)
    {:ok, _order} = MishkaCommerce.hold_order(thing(world, :two), "Glaze ran", as(world))

    assert %{to_ship: 2, on_hold: 1, packed: 0, delivered: 0, oldest: %DateTime{}} =
             Cards.stages(me(world))

    other = world |> store(:other) |> person(:owner)
    assert %{to_ship: 0, on_hold: 0, oldest: nil} = Cards.stages(me(other))
  end

  test "the last orders come first, without the tests" do
    world = shop() |> sold(:one) |> sold(:two) |> sold(:tried)
    Ash.Seed.update!(thing(world, :tried), %{test: true}, tenant: site_id(world))
    assert [two, one] = Cards.latest(me(world))
    assert {two.id, one.id} == {thing(world, :two).id, thing(world, :one).id}
    assert [_only] = Cards.latest(me(world), 1)
  end

  test "the words searched and the pages seen are of the store alone" do
    world = shop()
    opts = [tenant: site_id(world), authorize?: false]
    today = Date.utc_today()

    for {term, count, found} <- [{"teapot", 3, 3}, {"kettle", 5, 0}],
        day <- [today, Date.add(today, -2)],
        do: searched(%{term: term, day: day, count: count, found: found}, opts)

    seen(%{kind: "shop", language: "en", currency: "USD", day: today, count: 7}, opts)

    assert [%{term: "kettle", count: 10, found: 0}, %{term: "teapot", count: 6, found: 6}] =
             Cards.searches(me(world))

    assert Cards.seen(me(world)) == 7
    other = world |> store(:other) |> person(:owner)
    assert Cards.searches(me(other)) == []
    assert Cards.seen(me(other)) == 0
  end

  test "a new store has its first steps, until an order comes" do
    world = world() |> store(:new) |> person(:owner)
    assert [products: false, delivery: false, payments: _, open: _] = Cards.first_steps(me(world))
    assert Cards.first_steps(Test.actor(nil, :master)) == nil

    sold = shop() |> sold(:one)
    assert Cards.first_steps(me(sold)) == nil
  end

  test "each asks the database as often for one order as for many" do
    world = shop() |> sold(:one)
    few = asked(world)
    world = Enum.reduce(1..4, world, &sold(&2, :"more_#{&1}"))
    assert asked(world) == few
  end

  defp asked(world) do
    user = me(world)

    for read <- [&Cards.stages/1, &Cards.latest/1, &Cards.short/1, &Cards.codes(&1, "month")],
        do: fn -> read.(user) end |> Test.queries() |> elem(1)
  end
end
