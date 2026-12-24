# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.TrackingTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Catalogue, Delivery, Parcels, Sales}
  import MishkaCommerce.Test.Stock, except: [ship: 4]

  alias MishkaCommerce.Delivery.{Shipment, Tracking}
  alias MishkaCommerce.Events

  defp kiln do
    world()
    |> store(:kiln)
    |> courier(fn _nothing_asked -> {:ok, []} end)
    |> person(:owner)
    |> live(:mug)
    |> stocked(:mug, 10)
    |> person(:packer)
  end

  defp packed(world, name \\ :first, order \\ :order) do
    world |> bought(order, mug: 1) |> packs(name, order) |> numbered(name, "AB#{name}")
  end

  defp ago(minutes), do: DateTime.add(DateTime.utc_now(), -minutes, :minute)

  test "a scan of the courier hands the parcel over and takes it off the shelf, by itself" do
    kiln()
    |> packed()
    |> heard(:first, [[key: "1", kind: :picked_up, at: ago(60), place: "Portland"]])
    |> assert_parcel(:first, :on_its_way)
    |> assert_at(:order, "shipped")
    |> assert_stock(:mug, on_shelf: 9, held: 0)
    |> heard(:first, [
      [key: "2", kind: :out, at: ago(30)],
      [key: "3", kind: :delivered, at: ago(5)]
    ])
    |> assert_parcel(:first, :delivered)
    |> assert_at(:order, "delivered")
    |> assert_stock(:mug, on_shelf: 9, held: 0)
  end

  test "what is said twice, late or in another order changes nothing twice" do
    all = [
      [key: "1", kind: :picked_up, at: ago(90)],
      [key: "2", kind: :moving, at: ago(60)],
      [key: "3", kind: :delivered, at: ago(5)]
    ]

    world =
      kiln()
      |> packed()
      |> heard(:first, [List.last(all)])
      |> assert_parcel(:first, :delivered)
      |> assert_stock(:mug, on_shelf: 9)
      |> heard(:first, Enum.reverse(all))
      |> heard(:first, all)
      |> assert_parcel(:first, :delivered)
      |> assert_stock(:mug, on_shelf: 9)

    assert %{delivered_at: there, scans: scans} = parcel(world, :first)
    assert DateTime.diff(DateTime.utc_now(), there, :minute) == 5

    assert Enum.sort(for %{by: :courier, kind: kind} <- scans, do: kind) == [
             :delivered,
             :moving,
             :picked_up
           ]
  end

  test "a scan that is no scan is left out, and the others stay" do
    world = packed(kiln())
    kept = %{"key" => "1", "kind" => "picked_up", "at" => DateTime.to_iso8601(ago(3))}
    wrong = [%{"kind" => "exploded", "at" => "2026-07-01T00:00:00Z"}, %{"kind" => "out"}, kept]

    assert {:ok, 1} =
             Tracking.heard(site_id(world), "test.any_courier", "AB first", wrong)

    assert_parcel(world, :first, :on_its_way)
  end

  test "a number of no parcel, or of another store, is nobody's" do
    world = packed(kiln())
    scan = [%{key: "1", kind: :delivered, at: ago(1)}]

    assert {:error, :unknown} = Tracking.heard(site_id(world), "test.any_courier", "NOPE", scan)
    assert {:error, :unknown} = Tracking.heard(site_id(world), "another.courier", "ABfirst", scan)

    other = store(world, :moss)

    assert {:error, :unknown} =
             Tracking.heard(site_id(other), "test.any_courier", "ABfirst", scan)

    assert_parcel(store(other, :kiln), :first, :packed)
  end

  test "a parcel that left while the shelf had fewer is shown, and settled once somebody counted" do
    ahead = [
      sold_out_way: :pre_order,
      pre_order_ship_by: Date.add(Date.utc_today(), 30),
      pre_order_cap: 3
    ]

    world =
      kiln()
      |> person(:owner)
      |> live(:pot, ahead)
      |> stocked(:pot, 1)
      |> person(:packer)
      |> bought(:order, pot: 2)
      |> packs(:first, :order)
      |> numbered(:first, "ABfirst")

    world =
      world
      |> heard(:first, [[key: "1", kind: :picked_up]])
      |> assert_parcel(:first, :on_its_way)

    refute parcel(world, :first).off_the_shelf

    world
    |> stocked(:pot, 3)
    |> does(:settle, :first)
    |> assert_stock(:pot, on_shelf: 2, held: 0)
  end

  test "a parcel nobody heard of for days is slow, and the store is told once" do
    world = kiln() |> packed() |> does(:hand_over, :first)
    quiet = %{quiet_from: ago(1)}
    Ash.Seed.update!(parcel(world, :first), quiet, tenant: site_id(world))
    assert parcel(world, :first).moves == :quiet

    look = fn world ->
      act(world, "looks after the parcels", fn _world ->
        AshOban.Test.schedule_and_run_triggers({Shipment, :go_quiet})
      end)
    end

    world =
      world
      |> hear(Events.shipment_quiet())
      |> look.()
      |> assert_told(Events.shipment_quiet(), &assert(&1.shipment.state == :on_its_way))
      |> look.()
      |> refute_told(Events.shipment_quiet())

    world = heard(world, :first, [[key: "9", kind: :moving]])
    assert parcel(world, :first).moves == :on_its_way
  end

  test "a parcel that is lost or comes back leaves its order where it is" do
    world = kiln() |> packed() |> does(:hand_over, :first) |> does(:lose, :first)
    assert_at(world, :order, "shipped")

    world
    |> does(:come_back, :first)
    |> assert_parcel(:first, :back)
    |> assert_at(:order, "shipped")
    |> assert_stock(:mug, on_shelf: 9)
  end

  test "nothing of the buyer is in a log, an event or a number that is counted" do
    world = kiln() |> packed()
    test = self()
    id = "tracking-#{System.unique_integer([:positive])}"

    :telemetry.attach_many(
      id,
      [[:mishka_cms, :commerce_delivery, :parcel], [:mishka_cms, :commerce_delivery, :scans]],
      fn _event, measured, about, _config -> send(test, {:counted, measured, about}) end,
      nil
    )

    on_exit(fn -> :telemetry.detach(id) end)
    world = hear(world, Events.shipment_moved())

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        world
        |> does(:hand_over, :first)
        |> heard(:first, [[key: "1", kind: :delivered, place: "Elm Street 5"]])
      end)

    %{ship_to: to, email: email, customer_name: name} = now(world, :order)
    secrets = [to_string(email), name, "Elm Street", "ABfirst" | Map.values(to || %{})]
    secrets = for text <- secrets, is_binary(text) and byte_size(text) > 2, do: text

    assert_receive {:counted, _count, _about}
    said = inspect([log, drain(), listen(world).news], limit: :infinity)
    for secret <- secrets, do: refute(said =~ secret, "#{secret} was told")
  end

  defp drain do
    receive do
      message -> [message | drain()]
    after
      0 -> []
    end
  end

  test "no action of the system is a person's" do
    world = packed(kiln())

    for action <- [:system_hear, :system_open, :system_look, :system_quiet, :system_buy_label] do
      refute Ash.can?(
               {Ash.get!(Shipment, thing(world, :first).id,
                  tenant: site_id(world),
                  authorize?: false
                ), action},
               person(world),
               tenant: site_id(world)
             )
    end
  end
end
