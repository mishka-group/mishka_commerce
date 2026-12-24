# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.ReadersTest do
  @moduledoc "What a card reads of the days: each number once, for the store of who asks, in its own currency."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Shop, except: [orders: 1, paid: 3]

  alias MishkaCommerce.{Amount, Numbers, Test}
  alias MishkaCommerce.Helpers.{Days, TimeZones}
  alias MishkaCommerce.Numbers.{Rebuilding, Span}
  alias MishkaCommerce.Orders.{Counts, Order, OrderEvent, OrderLine}

  defp me(world), do: person(world)

  defp ago(world, name, days, facts \\ []) do
    world = sold(world, name, facts)
    id = thing(world, name).id
    opts = [tenant: site_id(world), authorize?: false]
    back = &DateTime.add(&1, -days, :day)

    order = Ash.get!(Order, id, opts)
    at = %{placed_at: back.(order.placed_at), sold_at: order.sold_at && back.(order.sold_at)}
    Ash.Seed.update!(order, at, tenant: site_id(world))

    for %{order_id: ^id} = event <- Ash.read!(OrderEvent, opts),
        do: Ash.Seed.update!(event, %{at: back.(event.at)}, tenant: site_id(world))

    for %{order_id: ^id} = line <- Ash.read!(OrderLine, opts),
        do: Ash.Seed.update!(line, %{placed_at: back.(line.placed_at)}, tenant: site_id(world))

    world
  end

  defp counted(world, days) do
    today = TimeZones.today(site_id(world))
    Rebuilding.rebuild(site_id(world), Date.add(today, -days), today)
    world
  end

  test "a span ends today, and the one before it is as long" do
    today = ~D[2026-03-31]
    assert %{from: ~D[2026-03-02], was_from: ~D[2026-01-31]} = Span.of("month", today)
    assert %{was_till: ~D[2026-03-24]} = Span.of("week", today)

    assert %{from: ~D[2025-04-01], was_from: ~D[2024-04-01], was_till: ~D[2025-03-31]} =
             year = Span.of("year", today)

    assert length(Span.starts(year)) == 12
    assert List.last(Span.starts(year)) == ~D[2026-03-01]
    assert Span.slot(year, year.from, today) == 11
    assert Span.of("no such", today).name == "month"
    assert length(Span.starts(Span.of("quarter", today))) == 13
  end

  test "the days of a span add up, beside those before it" do
    world = shop() |> sold(:one) |> ago(:two, 3, costs: "30.00") |> ago(:old, 40) |> counted(45)
    read = Numbers.span(me(world), "month")

    assert [%{orders: 2, units: 2, sales: "80.00", total: "80.00"}] = plain(read.totals)
    assert [%{orders: 1, sales: "50.00"}] = plain(read.were)
    points = plain(read.points["USD"])
    assert length(points) == 30
    assert [%{sales: "50.00"}, _, _, %{sales: "30.00"} | _older] = Enum.reverse(points)
    assert Enum.sum_by(read.before["USD"], & &1.orders) == 1

    assert Amount.plain(Numbers.average(hd(read.totals))) == "40.00"
  end

  test "it is one read, however many orders there are" do
    world = shop()
    {_none, asked} = Test.queries(fn -> Numbers.span(me(world), "year") end)
    world = world |> sold(:one) |> ago(:two, 40) |> counted(41)
    assert {_some, ^asked} = Test.queries(fn -> Numbers.span(me(world), "year") end)
    assert asked <= 3
  end

  test "today hour by hour stands beside the same day a week ago" do
    world = shop() |> sold(:one) |> ago(:before, 7, costs: "20.00") |> counted(8)
    hours = Numbers.hours(me(world))
    zone = TimeZones.of(site_id(world))
    {_day, clock} = Days.shown(thing(world, :one).placed_at, zone)

    assert %{placed: 1} = Enum.at(hours.now, clock)
    assert %{placed: 1} = Enum.at(hours.before, clock)
    assert Amount.plain(hours.week_ago) == "20.00"
    assert length(hours.now) == 24
    assert Numbers.change(Enum.at(hours.now, clock).sales, hours.week_ago) == 150
  end

  test "the week says at which hour buyers order" do
    world = shop() |> sold(:one) |> sold(:two) |> ago(:last_week, 7) |> counted(8)
    assert [3] = world |> me() |> Numbers.week() |> Map.values()
  end

  test "how they paid, where it went and what sold best" do
    mug = Ash.UUIDv7.generate()
    book = Ash.UUIDv7.generate()

    line = fn id, name, quantity ->
      %{
        reference: name,
        product_id: id,
        name: name,
        quantity: quantity,
        unit: "10.00",
        total: "#{quantity * 10}.00"
      }
    end

    world =
      shop()
      |> sold(:one,
        lines: [line.(mug, "Mug", 3), line.(book, "Book", 1)],
        items: "40.00",
        total: "40.00",
        ship_to: %{country: "SE"}
      )
      |> sold(:two, lines: [line.(mug, "Mug", 2)], items: "20.00", total: "20.00")
      |> sold(:waits, paid: false)
      |> ago(:old, 50, ship_to: %{country: "FR"})

    user = me(world)

    assert %{all: 2, places: 2, rows: rows} = Numbers.places(user, "month")
    assert Enum.sort_by(rows, & &1.country) |> Enum.map(& &1.country) == ["SE", "US"]

    assert [%{id: ^mug, name: "Mug", units: 5, orders: 2} = best, %{id: ^book, units: 1}] =
             Numbers.products(user, "month")

    assert Amount.plain(best.sales) == "50.00"
    assert [%{orders: 2, totals: [total]}] = Numbers.ways(user, "month")
    assert Amount.plain(total) == "60.00"
  end

  test "who came back is known by the orders before" do
    world =
      shop()
      |> ago(:first, 60)
      |> sold(:again)
      |> sold(:new, email: "yui@example.com", customer_name: "Yui")

    assert %{buyers: 2, again: 1, best: [%{orders: 1} | _]} = Numbers.buyers(me(world), "month")
  end

  test "the goal of the month, and what it comes to at this pace" do
    world = shop()
    {:ok, _profile} = MishkaCommerce.set_store_goal(profile(world), %{goal: nil}, as(world))
    assert Numbers.goal(me(world)) == nil
    goal = Amount.of("USD", "100.00")

    {:ok, _profile} =
      MishkaCommerce.set_store_goal(profile(world), %{goal: goal}, as(world))

    world = sold(world, :one)
    assert %{share: 50, sales: sales, pace: pace} = Numbers.goal(me(world))
    assert Amount.plain(sales) == "50.00"
    assert Amount.compare(pace, sales) in [:gt, :eq]
  end

  test "a master reads every store, each currency on its own line" do
    world = shop() |> sold(:one) |> store(:tea, currency: "JPY") |> person(:owner)
    world = sold(world, :two, costs: "3000")
    master = Test.actor(nil, :master)

    totals = Numbers.today(master)
    assert %{sales: %{currency: :JPY}} = Enum.find(totals, &(&1.currency == "JPY"))
    assert Enum.find(totals, &(&1.currency == "USD")).orders >= 1

    here = Enum.find(Numbers.stores(master, "week", 100), &(&1.site_id == site_id(world)))
    assert [%{currency: "JPY", orders: 1}] = here.totals
    assert Numbers.stores(me(world), "week") == []
  end

  test "the sales of the orders page are those of today in the money of the store" do
    for {currency, costs} <- [{"USD", "50.00"}, {"JPY", "5000"}] do
      world = world() |> store(:one, currency: currency) |> person(:owner)
      world = sold(world, :sale, costs: costs)
      assert %{"sales" => [sales], "today" => 1} = Counts.of(me(world))
      assert Amount.same?(sales, Amount.of(currency, costs))

      query = Ash.Query.for_read(Order, :read, %{}, as(world))
      assert %{"all" => [all], "to_ship" => [to_ship]} = Counts.worth(query, me(world))
      for worth <- [all, to_ship], do: assert(Amount.same?(worth, sales))
    end
  end

  test "who may not read the orders gets no sum of them" do
    world = shop() |> sold(:one) |> person(:writer, ["admin:dashboard:blog:post"])
    assert [%{placed: 0, orders: 0, sales: "0.00"}] = plain(Numbers.today(me(world)))
    assert Numbers.ways(me(world), "month") == []
  end
end
