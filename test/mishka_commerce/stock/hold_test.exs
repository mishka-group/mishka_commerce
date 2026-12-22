# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.HoldTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock

  alias MishkaCommerce.Stock
  alias MishkaCommerce.Stock.Short

  defp shop, do: world() |> store(:kiln) |> live(:mug) |> live(:whisk)

  defp starts(world, cart, wanted),
    do: act(world, "#{cart} starts a checkout", &hold(&1, cart, wanted))

  defp pays(world, cart, wanted), do: act(world, "#{cart} pays", &take(&1, cart, wanted))

  defp short(%{last: {:error, %Short{variant_ids: ids}}} = world, products) do
    assert Enum.sort(ids) == Enum.sort(Enum.map(products, &variant(world, &1).id))
    world
  end

  test "a checkout holds units, the order takes them, a parcel sells them, and every number adds up" do
    shop()
    |> stocked(:mug, 5)
    |> starts(:ana, mug: 2)
    |> assert_ok()
    |> assert_stock(:mug, on_shelf: 5, held: 2, to_sell: 3)
    |> assert_adds_up()
    |> pays(:ana, mug: 2)
    |> assert_ok()
    |> assert_stock(:mug, on_shelf: 5, held: 2, to_sell: 3)
    |> act("sends one", &ship(&1, :ana, :first, mug: 1))
    |> assert_ok()
    |> assert_stock(:mug, on_shelf: 4, held: 1, to_sell: 3)
    |> assert_adds_up()
    |> act("sends the other", &ship(&1, :ana, :second, mug: 1))
    |> assert_stock(:mug, on_shelf: 3, held: 0, to_sell: 3)
    |> assert_adds_up()
  end

  test "the last units go to who comes first, and the refusal says no number" do
    world =
      shop()
      |> stocked(:mug, 3)
      |> starts(:ana, mug: 2)
      |> starts(:ben, mug: 2)
      |> short([:mug])
      |> assert_stock(:mug, held: 2, to_sell: 1)
      |> assert_adds_up()

    {:error, error} = world.last
    refute Exception.message(error) =~ ~r/\d/

    # Nothing at all of a cart is held when one line of it is short.
    world
    |> stocked(:whisk, 9)
    |> starts(:ben, whisk: 1, mug: 2)
    |> short([:mug])
    |> assert_stock(:whisk, held: 0)
    |> starts(:ben, whisk: 1, mug: 1)
    |> assert_ok()
    |> assert_stock(:mug, to_sell: 0, state: :sold_out)
  end

  test "asked again, a checkout holds what its cart says now and not twice" do
    shop()
    |> stocked(:mug, 5)
    |> stocked(:whisk, 5)
    |> starts(:ana, mug: 2)
    |> starts(:ana, mug: 2)
    |> assert_stock(:mug, held: 2)
    |> starts(:ana, mug: 1, whisk: 4)
    |> assert_stock(:mug, held: 1)
    |> assert_stock(:whisk, held: 4)
    |> starts(:ana, [])
    |> assert_stock(:mug, held: 0)
    |> assert_stock(:whisk, held: 0)
    |> assert_adds_up()
  end

  test "the Shop is taken from first, then the other places" do
    world =
      shop()
      |> stocked(:mug, 2)
      |> place(:back)
      |> stocked(:mug, 4, at: :back)
      |> starts(:ana, mug: 3)
      |> assert_stock(:mug, on_shelf: 6, held: 3, to_sell: 3)
      |> assert_adds_up()

    by_place = fn world ->
      %{levels: levels} =
        Ash.load!(shelf(world, :mug), :levels, tenant: site_id(world), authorize?: false)

      Map.new(levels, &{&1.location_id, {&1.on_shelf, &1.held}})
    end

    assert by_place.(world) == %{shop(world).id => {2, 2}, thing(world, :back).id => {4, 1}}

    world = starts(world, :ana, mug: 1)
    assert by_place.(world) == %{shop(world).id => {2, 1}, thing(world, :back).id => {4, 0}}
  end

  describe "a hold ends once" do
    test "by the clock, whose job may run twice" do
      shop()
      |> stocked(:mug, 1)
      |> starts(:ana, mug: 1)
      |> run_jobs()
      |> assert_stock(:mug, held: 1)
      |> wait_out()
      |> assert_stock(:mug, held: 0, to_sell: 1)
      |> run_jobs()
      |> wait_out()
      |> assert_stock(:mug, held: 0, to_sell: 1)
      |> assert_adds_up()
    end

    test "by the buyer who leaves, and not again" do
      leave = &Stock.release(site_id(&1), cart: id(&1, :ana))

      shop()
      |> stocked(:mug, 1)
      |> starts(:ana, mug: 1)
      |> act("leaves", leave)
      |> assert_ok()
      |> act("leaves again", leave)
      |> assert_ok()
      |> wait_out()
      |> assert_stock(:mug, held: 0, to_sell: 1)
      |> assert_adds_up()
    end

    test "by the order that takes it, after which the clock finds nothing" do
      shop()
      |> stocked(:mug, 1)
      |> starts(:ana, mug: 1)
      |> pays(:ana, mug: 1)
      |> pays(:ana, mug: 1)
      |> assert_ok()
      |> wait_out()
      |> assert_stock(:mug, held: 1, to_sell: 0)
      |> assert_adds_up()
    end
  end

  test "a payment after the time is over gets the units back while they are there, else says so" do
    shop()
    |> stocked(:mug, 1)
    |> starts(:ana, mug: 1)
    |> wait_out()
    |> pays(:ana, mug: 1)
    |> assert_ok()
    |> assert_stock(:mug, held: 1)
    |> act("cancels", &Stock.release(site_id(&1), order: id(&1, {:order, :ana})))
    |> assert_stock(:mug, held: 0)
    |> starts(:ben, mug: 1)
    |> wait_out()
    |> starts(:cem, mug: 1)
    |> pays(:ben, mug: 1)
    |> short([:mug])
    |> assert_stock(:mug, held: 1)
    |> assert_adds_up()
  end

  test "an order keeps other units when it is changed, and a parcel taken back is its own again" do
    retake = fn wanted ->
      &Stock.retake(lines(&1, wanted), site_id(&1), order: id(&1, {:order, :ana}))
    end

    world =
      shop()
      |> stocked(:mug, 5)
      |> stocked(:whisk, 5)
      |> pays(:ana, mug: 2)
      |> act("changes the order", retake.(mug: 1, whisk: 3))
      |> assert_ok()
      |> assert_stock(:mug, held: 1)
      |> assert_stock(:whisk, held: 3)
      |> act("sends all", &ship(&1, :ana, :box, mug: 1, whisk: 3))
      |> act("sends it again", &ship(&1, :ana, :box, mug: 1, whisk: 3))
      |> assert_ok()
      |> assert_stock(:whisk, on_shelf: 2, held: 0)

    back = &Stock.unship(site_id(&1), order: id(&1, {:order, :ana}), shipment: id(&1, :box))

    world
    |> act("takes the parcel back", back)
    |> assert_ok()
    |> act("takes the parcel back again", back)
    |> assert_stock(:whisk, on_shelf: 5, held: 3)
    |> assert_stock(:mug, on_shelf: 5, held: 1)
    |> assert_adds_up()
    |> act("sends more than it has", &ship(&1, :ana, :box2, mug: 2))
    |> short([:mug])
  end

  test "what comes back goes on the shelf once" do
    back = &Stock.put_back(lines(&1, mug: 1), site_id(&1), source: {"return", "r1"})

    shop()
    |> stocked(:mug, 1)
    |> act("puts it back", back)
    |> act("puts it back again", back)
    |> assert_ok()
    |> assert_stock(:mug, on_shelf: 2)
    |> assert_adds_up()
  end

  describe "a set" do
    test "takes all its parts or none, and shares them with their own sale" do
      shop()
      |> live(:box, parts: [mug: 1, whisk: 2])
      |> stocked(:mug, 4)
      |> stocked(:whisk, 5)
      |> assert_stock(:box, to_sell: 2, on_shelf: 0)
      |> starts(:ana, box: 1, whisk: 1)
      |> assert_stock(:whisk, held: 3, to_sell: 2)
      |> assert_stock(:mug, held: 1)
      |> starts(:ben, box: 2)
      |> short([:whisk])
      |> assert_stock(:mug, held: 1)
      |> starts(:ben, box: 1)
      |> assert_ok()
      |> assert_stock(:box, to_sell: 0, state: :sold_out)
      |> assert_adds_up()
    end
  end

  describe "selling on after it is sold out" do
    test "goes up to the cap, and the next units that come are theirs" do
      shop()
      |> live(:pot,
        sold_out_way: :pre_order,
        pre_order_ship_by: Date.add(Date.utc_today(), 30),
        pre_order_cap: 3
      )
      |> stocked(:pot, 1)
      |> starts(:ana, pot: 1)
      |> starts(:ben, pot: 2)
      |> assert_ok()
      |> assert_stock(:pot, on_shelf: 1, held: 1, pre_ordered: 2, to_sell: 0)
      |> starts(:cem, pot: 2)
      |> short([:pot])
      |> pays(:ben, pot: 2)
      |> act("sends what is not there", &ship(&1, :ben, :box, pot: 2))
      |> short([:pot])
      |> assert_adds_up()
      |> stocked(:pot, 5)
      |> assert_stock(:pot, on_shelf: 6, to_sell: 3)
      |> act("sends it", &ship(&1, :ben, :box, pot: 2))
      |> assert_ok()
      |> assert_stock(:pot, on_shelf: 4, held: 1, pre_ordered: 0, to_sell: 3)
      |> assert_adds_up()
    end
  end

  test "what nobody counts is never short" do
    shop()
    |> live(:lesson, count_stock: false)
    |> starts(:ana, lesson: 50)
    |> assert_ok()
    |> pays(:ana, lesson: 50)
    |> act("sends it", &ship(&1, :ana, :box, lesson: 50))
    |> assert_ok()
  end

  test "what is held, refused and given back by the clock is told to whoever measures, with no buyer in it" do
    world = shop() |> stocked(:mug, 2)
    site_id = site_id(world)

    moments =
      for name <- [:held, :hold_refused, :hold_expired], do: [:mishka_cms, :commerce_stock, name]

    MishkaCommerce.Test.watch_telemetry(moments, site_id)

    world |> starts(:ana, mug: 2) |> starts(:ben, mug: 1) |> wait_out()

    assert_receive {:telemetry, [_, _, :held], %{units: 2}, _facts}
    assert_receive {:telemetry, [_, _, :hold_refused], %{variants: 1}, facts}
    assert_receive {:telemetry, [_, _, :hold_expired], %{variants: 1}, _facts}
    refute Map.has_key?(facts, :cart_id)
  end
end
