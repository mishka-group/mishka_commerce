# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.TotalsTest do
  @moduledoc "The totals of a day and of an hour, moved by what an order does, and repaired at night."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Shop, except: [orders: 1, paid: 3]

  alias MishkaCommerce.{Amount, Numbers, Test}
  alias MishkaCommerce.Helpers.{Days, TimeZones}
  alias MishkaCommerce.Numbers.{DayTotal, HourTotal, Rebuilding}
  alias MishkaCommerce.Orders.{Changing, Order, OrderEvent}
  alias MishkaCommerce.Test.{Orders, Provider, Shop}

  setup do
    world = shop()
    Orders.real(world)
    %{world: world, bank: Provider.start()}
  end

  defp waits(world, facts \\ []), do: sold(world, :sale, [paid: false] ++ facts)

  defp pays(world, bank) do
    order = now(world, :sale)
    {:ok, %{checkout: checkout}} = rest(world, %{id: order.id, total: order.total})
    Shop.paid(world, bank, checkout)
    drives(world)
  end

  defp gives_back(world, press, amount) do
    more = if amount, do: %{amount: Amount.of("USD", amount)}, else: %{}
    id = thing(world, :sale).id
    {:ok, _order} = MishkaCommerce.give_order_money_back(id, press, more, as(world))
    drives(world)
  end

  defp today(world), do: world |> as() |> Keyword.fetch!(:actor) |> Numbers.today() |> plain()

  defp of(resource, world), do: Ash.read!(resource, tenant: site_id(world), authorize?: false)

  defp a_day_ago(world) do
    site_id = site_id(world)

    for {resource, fields} <- [{Order, [:placed_at, :sold_at]}, {OrderEvent, [:at]}],
        row <- of(resource, world),
        do: Ash.Seed.update!(row, back(row, fields, &DateTime.add(&1, -1, :day)), tenant: site_id)

    for {resource, field, back} <- [
          {DayTotal, :day, &Date.add(&1, -1)},
          {HourTotal, :day, &Date.add(&1, -1)}
        ],
        row <- of(resource, world),
        do: Ash.Seed.update!(row, back(row, [field], back), tenant: site_id)

    world
  end

  defp back(row, fields, back), do: Map.new(fields, &{&1, back.(Map.fetch!(row, &1))})

  test "an order that is placed and paid moves the totals of today", %{world: world} do
    assert [%{currency: "USD", placed: 0, orders: 0, sales: "0.00"}] = today(world)

    lines = [%{reference: "one", name: "Mug", quantity: 3, unit: "20.00", total: "60.00"}]
    bought = [lines: lines, items: "60.00", delivery_price: "7.00", tax_total: "4.00"]
    world = waits(world, [total: "71.00"] ++ bought)
    assert [%{placed: 1, orders: 0, units: 0, sales: "0.00", total: "0.00"}] = today(world)

    pay(world, now(world, :sale))

    assert [
             %{
               placed: 1,
               orders: 1,
               units: 3,
               items: "60.00",
               discount: "0.00",
               delivery_price: "7.00",
               tax_total: "4.00",
               total: "71.00",
               sales: "71.00",
               refunds: "0.00"
             }
           ] = today(world)

    assert [%{placed: 1, orders: 1, sales: "71.00"}] = plain(of(HourTotal, world))
  end

  test "an order that is taken back takes its totals with it", %{world: world} do
    me = self()

    Ash.transact(Order, fn ->
      send(me, world |> sold(:sale) |> today())
      {:error, :taken_back}
    end)

    assert_received [%{orders: 1, sales: "50.00"}]
    assert [%{orders: 0, sales: "0.00"}] = today(world)
  end

  test "a refund moves the day it is given on, and an order back whole is sold no more",
       context do
    world = context.world |> waits() |> pays(context.bank) |> a_day_ago()
    [yesterday] = of(DayTotal, world)

    gives_back(world, "a", "20.00")
    assert [%{orders: 0, sales: "-20.00", refunds: "20.00"}] = today(world)
    assert plain(Ash.reload!(yesterday, authorize?: false)) == plain(yesterday)

    gives_back(world, "b", nil)
    assert [%{sales: "-50.00", refunds: "50.00"}] = today(world)

    assert %{orders: 0, units: 0, total: "0.00", sales: "50.00"} =
             plain(Ash.reload!(yesterday, authorize?: false))
  end

  test "a test order moves nothing", %{bank: bank} do
    world = shop(world(), :kiln, mode: :test)
    Orders.real(world)
    Shop.paid(world, bank, opened(world))
    drives(world)

    assert [%{test: true, payment_state: :paid}] = of(Order, world)
    assert of(DayTotal, world) == []
    assert of(HourTotal, world) == []
  end

  test "a changed order moves what it is worth on the day it was sold", context do
    lines = [%{reference: "one", name: "Mug", quantity: 3, unit: "50.00", total: "150.00"}]

    world =
      context.world
      |> waits(lines: lines, items: "150.00", total: "150.00")
      |> pays(context.bank)
      |> a_day_ago()

    %{lines: [line], version: seen} = order = now(world, :sale)
    {:ok, asked} = Changing.builder(%{lines: [%{line_id: line.id, quantity: 2}], seen: seen})
    {:ok, _changed} = Changing.change(order, asked, as(world))
    drives(world)

    assert [%{orders: 1, units: 2, total: "100.00", sales: "150.00"}] =
             DayTotal |> of(world) |> Enum.filter(&(&1.orders == 1)) |> plain()
  end

  test "the day and the hour are those of the store" do
    zone = another_day()
    world = world() |> store(:tea, time_zone: zone, currency: "USD") |> person(:owner)
    Orders.real(world)
    world = sold(world, :sale)

    assert [%{day: day}] = of(DayTotal, world)
    {_day, clock} = Days.shown(thing(world, :sale).placed_at, zone)
    assert day == TimeZones.today(site_id(world))
    assert day != Date.utc_today()
    assert [%{day: ^day, clock: ^clock}] = of(HourTotal, world)
  end

  test "two currencies are never added up", %{world: world} do
    world = sold(world, :sale)
    add = %{day: TimeZones.today(site_id(world)), currency: "EUR", sales: Amount.of("EUR", 7)}
    Ash.create!(DayTotal, add, action: :system_add, tenant: site_id(world), authorize?: false)

    assert [%{currency: "USD", sales: "50.00"}, %{currency: "EUR", sales: "7.00"}] = today(world)
  end

  describe "the night" do
    @drift [:mishka_cms, :commerce_numbers, :drift]
    @rebuilt [:mishka_cms, :commerce_numbers, :rebuild]

    test "repairs what drifted, and says how much did", context do
      world = context.world |> waits() |> pays(context.bank)
      gives_back(world, "a", "20.00")
      right = {numbers(DayTotal, world), numbers(HourTotal, world)}

      planted = [orders: 9, sales: Amount.of("USD", 1), units: 0]
      planted(DayTotal, world, planted)
      planted(HourTotal, world, orders: 4)
      assert {numbers(DayTotal, world), numbers(HourTotal, world)} != right

      Test.watch_telemetry([@drift, @rebuilt], site_id(world))
      assert :ok = Rebuilding.nightly()

      assert {numbers(DayTotal, world), numbers(HourTotal, world)} == right
      assert_received {:telemetry, @drift, %{days: 1}, %{day: _day, currency: "USD"}}
      assert_received {:telemetry, @rebuilt, %{days: 2, drifted: 1}, _of_the_store}

      assert :ok = Rebuilding.nightly()
      refute_received {:telemetry, @drift, _measured, _about}
    end

    test "writes a day nobody counted, and drops one that nothing happened on", context do
      world = context.world |> waits() |> pays(context.bank)
      right = numbers(DayTotal, world)
      Enum.each(of(DayTotal, world), &Ash.Seed.update!(&1, %{day: ~D[2020-01-01]}))

      Rebuilding.rebuild(site_id(world), ~D[2020-01-01], ~D[2020-01-01])
      assert of(DayTotal, world) == []

      today = TimeZones.today(site_id(world))
      Rebuilding.rebuild(site_id(world), today, today)
      assert numbers(DayTotal, world) == right
    end

    defp numbers(resource, world) do
      resource
      |> of(world)
      |> plain()
      |> Enum.map(&Map.drop(&1, [:id, :site, :__meta__, :__metadata__]))
      |> Enum.reject(&(&1.placed == 0 and &1.sales == "0.00"))
    end

    defp planted(resource, world, facts) do
      Enum.each(of(resource, world), &Ash.Seed.update!(&1, Map.new(facts)))
    end
  end
end
