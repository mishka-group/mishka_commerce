# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.NeedsTest do
  @moduledoc "What waits for a person, the same in the bell and on the Overview, and what the search of the top bar finds."

  use MishkaCommerce.Test.Case, async: false

  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Shop, except: [orders: 1, paid: 3]

  alias MishkaCmsCore.Layouts.{TopbarNeeds, TopbarSearch}
  alias MishkaCommerce.Numbers.Needs
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.Hooks

  defp needs(world), do: Map.new(Needs.of(person(world)), &{&1.id, &1})

  defp bell(world) do
    user = person(world)

    TopbarNeeds.collect(%{
      current_user: user,
      current_site: nil,
      current_path: "/admin",
      view: nil
    })
    |> Enum.filter(&(&1.group_id == "mishka_commerce"))
  end

  defp found(world, text) do
    TopbarSearch.collect(text, %{
      current_user: person(world),
      current_site: nil,
      current_path: "/admin/dashboard/commerce",
      view: nil
    })
    |> Map.new(&{&1.id, &1.rows})
  end

  defp holds(world, name) do
    {:ok, _order} = MishkaCommerce.hold_order(thing(world, name), "Glaze ran", as(world))
    world
  end

  test "an order on hold waits, with its number, and opens the list of them" do
    world = shop() |> sold(:one) |> sold(:two)
    refute is_map_key(needs(world), "orders_waiting-held")
    world = world |> holds(:one) |> holds(:two)

    assert %{count: 2, detail: detail, link: link, tone: :warn} =
             needs(world)["orders_waiting-held"]

    assert detail =~ thing(world, :one).number
    assert detail =~ "and 1 more"
    assert link == "/admin/dashboard/commerce/orders?orders_filter_lane=on_hold"
  end

  test "the bell says the very same list" do
    world = shop() |> sold(:one) |> holds(:one)
    lines = Needs.of(person(world))
    assert [_ | _] = lines

    assert Enum.map(bell(world), &{&1.id, &1.title, &1.count, &1.link}) ==
             Enum.map(lines, &{"commerce-" <> &1.id, &1.title, &1.count, &1.link})
  end

  test "each line is for who may settle it" do
    world = shop() |> sold(:one) |> holds(:one)
    assert is_map_key(needs(world), "orders_waiting-held")
    clerk = person(world, :stock_clerk, ["admin:dashboard:commerce:stock"])
    refute is_map_key(needs(clerk), "orders_waiting-held")
  end

  test "one store never sees what waits in another, and a master sees both" do
    world = shop() |> sold(:one) |> holds(:one) |> store(:other) |> person(:owner)
    refute is_map_key(needs(world), "orders_waiting-held")
    lines = Test.actor(nil, :master) |> Needs.of() |> Map.new(&{&1.id, &1.count})
    assert lines["orders_waiting-held"] >= 1
  end

  test "a plugin adds a line, a store turns it off, and one that fails takes nobody with it" do
    world = shop() |> sold(:one) |> holds(:one) |> plug_in(Hooks.LateCourier)

    assert %{title: "A courier did not come", count: 3} =
             needs(world)["my_shop.late_courier-late"]

    refute is_map_key(needs(world), "my_shop.late_courier-nowhere")
    refute is_map_key(needs(world), "my_shop.late_courier-none")

    world = plug_in(world, Hooks.BrokenNeed)
    assert is_map_key(needs(world), "orders_waiting-held")
    switch(world, "my_shop.late_courier", false)
    refute is_map_key(needs(world), "my_shop.late_courier-late")
  end

  test "the search finds an order, a product and a customer, each for who may see them" do
    world = shop() |> sold(:hers, customer_name: "Maya Lindqvist", email: "maya@example.com")
    order = thing(world, :hers)
    all = found(world, "lindqvist")
    assert [%{title: number, link: link}] = all["commerce-order"]
    assert number == order.number
    assert link == "/admin/dashboard/commerce/orders/#{order.id}"
    assert [%{title: "Maya Lindqvist"}] = all["commerce-customer"]

    clerk = person(world, :clerk, ["admin:dashboard:commerce:order"])
    assert ["commerce-order"] = clerk |> found("lindqvist") |> Map.keys()
    writer = person(world, :writer, ["admin:dashboard:blog:post"])
    assert found(writer, "lindqvist") == %{}

    other = world |> store(:other) |> person(:owner)
    assert found(other, "lindqvist") == %{}
  end
end
