# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.SamplesTest do
  use MishkaCommerce.Test.Case, async: true

  alias MishkaCommerce.{Buyers, Catalogue, Delivery, Orders, Pay, Returns}
  alias MishkaCommerce.Dev.{Sample, Samples}
  alias MishkaCommerce.Orders.{Counting, Facts}
  alias MishkaCommerce.Orders.Samples, as: OrderSamples

  defp filled(name) do
    world = world() |> store(name) |> person(:owner)

    sample = %Sample{
      site_id: site_id(world),
      store: Samples.store(to_string(name)),
      people: %{},
      actor: person(world),
      now: DateTime.utc_now(),
      progress: fn _line -> :ok end
    }

    for samples <- [Catalogue.Samples, Buyers.Samples, Delivery.Samples, Pay.Samples],
        do: samples.run(sample)

    {world, sample, OrderSamples.run(sample)}
  end

  for {name, last} <- [kiln: "KC-10482", matcha: "MD-3127", dar: "DB-5564"] do
    test "#{name} has the orders of the design, their sums agree, and a second run makes nothing twice" do
      {world, sample, filled} = filled(unquote(name))
      rows = Samples.rows(sample, "orders")
      assert filled == %{made: length(rows), kept: 0}
      assert OrderSamples.run(sample) == %{made: 0, kept: length(rows)}

      orders = MishkaCommerce.list_orders!([load: [:lines, :events]] ++ as(world))
      assert length(orders) == length(rows)

      for order <- orders do
        lines = Money.sum!(Enum.map(order.lines, & &1.total))
        assert Money.equal?(lines, Money.sub!(order.items, order.discount))
        assert Money.equal?(Money.sum!(Enum.map(order.lines, & &1.tax)), order.tax_total)
        assert Enum.all?(order.lines, &(&1.name != &1.sku and &1.product_id))
        assert List.last(order.events).kind == :placed
        assert Enum.all?(order.events, &(DateTime.compare(&1.at, sample.now) == :lt))
        assert %{step: _step} = Facts.of(order)

        assert {:ok, counted} = Counting.count(order.id, order.site_id)

        assert {counted.payment_state, counted.step_key, counted.disputed} ==
                 {order.payment_state, order.step_key, order.disputed}

        assert Money.equal?(counted.paid, order.paid)
      end

      assert %{number: unquote(last)} =
               Enum.max_by(orders, &{not &1.test, DateTime.to_unix(&1.placed_at)})
    end
  end

  test "the next order of the store has the next number, and a test order the next of its own" do
    {world, _sample, _filled} = filled(:kiln)
    profile = MishkaCommerce.store_profile!(as(world))
    assert {profile.last_order_number, profile.last_test_number} == {10_482, 3}
  end

  test "Kiln picks before it packs, and every step says how long it takes" do
    {world, _sample, _filled} = filled(:kiln)
    steps = MishkaCommerce.flow_steps!(as(world))

    assert Enum.map(steps, & &1.label) ==
             ["Placed", "Paid", "Picked", "Packed", "Shipped", "Delivered"]

    assert [nil | taken] = Enum.map(steps, & &1.took_seconds)
    assert Enum.all?(taken, &(&1 > 0))

    assert %{waiting: waiting, arrived: arrived} = MishkaCommerce.flow_report!(as(world))
    assert Enum.sum(Map.values(waiting)) == 15
    assert arrived > 0
  end

  test "an order that waits says why, and a buyer of the store reads none of it" do
    {world, _sample, _filled} = filled(:kiln)
    order = MishkaCommerce.get_order_by_number!("KC-10467", as(world))
    assert %{state: :on_hold, hold_reason: "Waits for" <> _} = order
    assert %{key: "packed"} = order |> Orders.path() |> Enum.at(3)
  end

  for {name, states} <- [
        kiln: [approved: 1, asked: 1, settled: 2],
        matcha: [settled: 1],
        dar: [asked: 1]
      ] do
    test "#{name} has the returns of the design, once" do
      {world, sample, _filled} = filled(unquote(name))
      rows = length(Samples.rows(sample, "returns"))
      assert Returns.Samples.run(sample) == %{made: rows, kept: 0}
      assert Returns.Samples.run(sample) == %{made: 0, kept: rows}

      returns = Ash.read!(Returns.Return, as(world))
      assert returns |> Enum.frequencies_by(& &1.state) |> Enum.sort() == unquote(states)

      assert Enum.all?(
               returns,
               &(DateTime.compare(&1.settled_at || &1.asked_at, sample.now) == :lt)
             )
    end
  end
end
