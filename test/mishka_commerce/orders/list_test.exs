# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.ListTest do
  @moduledoc "The tabs, filters and counts of the orders list, against orders whose place is known."

  use MishkaCommerce.DataCase, async: true

  require Ash.Query

  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Orders.{Counts, Order, OrderList}

  defp shop, do: world() |> store(:kiln) |> person(:owner)

  defp set(world, name, facts) do
    order = Ash.Seed.update!(now(world, name), Map.new(facts), tenant: site_id(world))
    thing(world, name, order)
  end

  defp found(world, filter, value) do
    ids =
      Order
      |> OrderList.narrow(filter, value, site_id(world))
      |> Ash.Query.filter(not test)
      |> Ash.read!(as(world))
      |> Enum.map(& &1.id)

    for {name, %Order{id: id}} <- world.things, id in ids, do: name
  end

  defp many do
    shop()
    |> sold(:new)
    |> sold(:packed)
    |> moves(:packed, "packed")
    |> sold(:sent)
    |> moves(:sent, "packed")
    |> moves(:sent, "shipped")
    |> sold(:done)
    |> moves(:done, "packed")
    |> moves(:done, "shipped")
    |> moves(:done, "delivered")
    |> sold(:unpaid, paid: false)
    |> sold(:held)
    |> act(
      "holds it",
      &MishkaCommerce.hold_order(thing(&1, :held), "Is the address right?", as(&1))
    )
    |> sold(:back)
    |> set(:back, payment_state: :partly_refunded, refunded: Money.new(:USD, 1))
    |> sold(:disputed)
    |> set(:disputed, disputed: true)
    |> sold(:trial)
    |> set(:trial, test: true)
  end

  test "each tab shows the orders of its name, and counts as many" do
    world = many()

    shown = %{
      "to_ship" => [:back, :disputed, :new],
      "on_hold" => [:held],
      "packed" => [:packed],
      "on_its_way" => [:sent],
      "delivered" => [:done],
      "awaiting" => [:unpaid],
      "refunded" => [:back],
      "failed" => [:disputed]
    }

    counts = Counts.of(person(world))

    for {lane, names} <- shown do
      assert Enum.sort(found(world, :lane, lane)) == names
      assert counts[lane] == length(names), lane
    end

    assert counts["all"] == 8
    assert counts["tests"] == 1
    assert counts["today"] == 8
  end

  test "the counts are one read, however many orders there are" do
    world = shop()
    user = person(world)
    {_none, asked} = MishkaCommerce.Test.queries(fn -> Counts.of(user) end)
    world |> sold(:one) |> sold(:two) |> sold(:three)
    assert {%{"all" => 3}, ^asked} = MishkaCommerce.Test.queries(fn -> Counts.of(user) end)
  end

  test "an order is found by its number, its buyer, its city and what is in it" do
    world =
      shop()
      |> sold(:hers,
        email: "maya@example.com",
        customer_name: "Maya Lindqvist",
        ship_to: %{country: "SE", city: "Uppsala"},
        lines: [
          %{
            reference: "one",
            name: "Speckled Mug",
            sku: "KC-MUG-SPK",
            quantity: 1,
            unit: "50.00",
            total: "50.00"
          }
        ]
      )
      |> sold(:another)

    "KC-" <> digits = number = thing(world, :hers).number

    for text <- ["#" <> number, digits, "LINDQ", "maya@", "uppsala", "speckled", "kc-mug"],
        do: assert(found(world, :q, text) == [:hers], text)

    assert found(world, :q, "nobody") == []
    assert Enum.sort(found(world, :q, " ")) == [:another, :hers]
  end

  test "a step of the flow has the orders that wait at it" do
    world = many()
    assert Enum.sort(found(world, :mark, "step:packed")) == [:packed]
    assert found(world, :mark, "step:nothing") == []
  end

  test "today is the day of the store" do
    zone = another_day()
    world = world() |> store(:far, time_zone: zone) |> person(:owner) |> sold(:now) |> sold(:old)
    before = zone |> DateTime.now!() |> DateTime.to_date() |> DateTime.new!(~T[00:00:00], zone)

    world =
      set(world, :old, placed_at: before |> DateTime.add(-1) |> DateTime.shift_zone!("Etc/UTC"))

    assert found(world, :period, "today") == [:now]
    assert Enum.sort(found(world, :period, "week")) == [:now, :old]
    assert Counts.of(person(world))["today"] == 1
  end

  test "a store counts its own, and a master every one" do
    world = shop() |> sold(:here) |> store(:other) |> person(:owner) |> sold(:there)
    assert Counts.of(person(world))["all"] == 1
    master = MishkaCommerce.Test.actor(nil, :master)
    assert Counts.of(master)["all"] >= 2
  end

  test "a store's own step between two of the core keeps the order in its tab" do
    world = shop()

    {:ok, _step} =
      MishkaCommerce.add_flow_step(
        %{name: "Picked", who: "warehouse", target_hours: 4, after: "paid"},
        as(world)
      )

    world = sold(world, :new)
    key = step(world, "Picked").key
    world = moves(world, :new, key)
    assert_at(world, :new, key)
    assert found(world, :lane, "to_ship") == [:new]
  end
end
