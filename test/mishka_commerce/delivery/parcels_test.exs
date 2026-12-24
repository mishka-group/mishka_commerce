# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.ParcelsTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Catalogue, Parcels, Sales}
  import MishkaCommerce.Test.Stock, except: [ship: 4]

  @pickup %{
    key: "pickup:0190a5b0-0000-7000-8000-000000000001",
    name: "Pick up",
    pickup_point_id: "0190a5b0-0000-7000-8000-000000000001"
  }

  @ahead [
    sold_out_way: :pre_order,
    pre_order_ship_by: Date.add(Date.utc_today(), 30),
    pre_order_cap: 3
  ]

  defp kiln(on_shelf \\ 10) do
    world()
    |> store(:kiln)
    |> person(:owner)
    |> live(:mug)
    |> live(:bowl)
    |> stocked(:mug, on_shelf)
    |> stocked(:bowl, 10)
    |> person(:packer)
  end

  describe "a parcel" do
    test "has everything of the order that nobody packed, and brings it to Packed" do
      world = kiln() |> bought(:order, mug: 2, bowl: 1) |> packs(:box, :order) |> assert_ok()

      assert %{part: 1, state: :packed, way: :sent, weight_grams: 900} =
               parcel = parcel(world, :box)

      assert [%{name: "mug", quantity: 2}, %{name: "bowl", quantity: 1}] = parcel.lines
      world |> assert_at(:order, "packed") |> assert_stock(:mug, on_shelf: 10, held: 2)
    end

    test "takes its pieces off the shelf once, as the courier gets it" do
      world =
        kiln()
        |> bought(:order, mug: 2)
        |> packs(:box, :order)
        |> does(:hand_over, :box)
        |> assert_ok()

      world
      |> assert_at(:order, "shipped")
      |> assert_stock(:mug, on_shelf: 8, held: 0)
      |> does(:hand_over, :box)
      |> assert_refused()
      |> assert_stock(:mug, on_shelf: 8, held: 0)
      |> assert_adds_up()
    end

    test "that is taken back gives them back, and the order goes back with it" do
      kiln()
      |> bought(:order, mug: 2)
      |> packs(:box, :order)
      |> does(:hand_over, :box)
      |> does(:take_back, :box)
      |> assert_ok()
      |> assert_parcel(:box, :packed)
      |> assert_at(:order, "packed")
      |> assert_stock(:mug, on_shelf: 10, held: 2)
      |> does(:hand_over, :box)
      |> assert_ok()
      |> assert_stock(:mug, on_shelf: 8, held: 0)
      |> assert_adds_up()
    end

    test "that is opened again has nothing in it, and the order waits to be packed" do
      world =
        kiln()
        |> bought(:order, mug: 2)
        |> packs(:box, :order)
        |> does(:open, :box)
        |> assert_ok()
        |> assert_at(:order, "paid")
        |> packs(:again, :order)
        |> assert_ok()
        |> assert_at(:order, "packed")

      assert parcel(world, :again).part == 2
    end

    test "is not handed over when the shelf has fewer, and says of what" do
      world =
        kiln()
        |> person(:owner)
        |> live(:pot, @ahead)
        |> stocked(:pot, 1)
        |> person(:packer)
        |> bought(:order, pot: 2)
        |> packs(:box, :order)

      world
      |> does(:hand_over, :box)
      |> assert_refused("not enough of pot")
      |> assert_parcel(:box, :packed)
      |> assert_at(:order, "packed")
      |> assert_adds_up()
    end
  end

  describe "an order in two parcels" do
    test "is Packed with the last of them, Shipped when both left and Delivered when both are there" do
      world =
        kiln()
        |> bought(:order, mug: 3, bowl: 1)
        |> packs(:one, :order, pieces: [mug: 2])
        |> assert_ok()
        |> assert_at(:order, "paid")
        |> does(:hand_over, :one)
        |> assert_ok()
        |> assert_at(:order, "paid")
        |> assert_stock(:mug, on_shelf: 8, held: 1)
        |> packs(:two, :order)
        |> assert_ok()
        |> assert_at(:order, "packed")

      assert [%{name: "mug", quantity: 1}, %{name: "bowl", quantity: 1}] =
               parcel(world, :two).lines

      world
      |> does(:hand_over, :two)
      |> assert_at(:order, "shipped")
      |> does(:arrive, :one)
      |> assert_ok()
      |> assert_at(:order, "shipped")
      |> does(:arrive, :two)
      |> assert_ok()
      |> assert_at(:order, "delivered")
      |> assert_stock(:mug, on_shelf: 7, held: 0)
      |> assert_adds_up()
    end

    test "has never more of a line than was bought" do
      kiln()
      |> bought(:order, mug: 3)
      |> packs(:one, :order, pieces: [mug: 2])
      |> packs(:two, :order, pieces: [mug: 2])
      |> assert_refused()
      |> packs(:two, :order, pieces: [mug: 1])
      |> assert_ok()
      |> packs(:three, :order)
      |> assert_refused()
    end
  end

  describe "who moves the order itself" do
    test "packs and hands over what is left of it" do
      world =
        kiln()
        |> bought(:order, mug: 3)
        |> packs(:one, :order, pieces: [mug: 1])
        |> moves(:order, "packed")
        |> assert_ok()

      assert [%{part: 1}, %{part: 2, lines: [%{quantity: 2}]}] = parcels(world, :order)

      world = world |> moves(:order, "shipped") |> assert_ok()
      assert [:on_its_way, :on_its_way] = Enum.map(parcels(world, :order), & &1.state)
      assert_stock(world, :mug, on_shelf: 7, held: 0)
    end

    test "and takes a step back, takes back the parcels of that step" do
      world =
        kiln()
        |> bought(:order, mug: 1)
        |> moves(:order, "packed")
        |> moves(:order, "shipped")
        |> act(
          "takes it back",
          &MishkaCommerce.step_order_back(now(&1, :order), "shipped", as(&1))
        )
        |> assert_ok()
        |> assert_at(:order, "packed")
        |> assert_stock(:mug, on_shelf: 10, held: 1)

      assert [%{state: :packed}] = parcels(world, :order)
    end

    test "moves one of files alone without a parcel" do
      line = %{
        reference: "a",
        name: "A file",
        quantity: 1,
        unit: "50.00",
        total: "50.00",
        delivered: false
      }

      world =
        kiln()
        |> sold(:file, lines: [line], delivery: nil, ship_to: nil)
        |> moves(:file, "packed")

      assert [] = parcels(world, :file)
    end
  end

  describe "an order that waits" do
    test "is not packed while it is not paid or on hold" do
      kiln()
      |> bought(:unpaid, [mug: 1], paid: false)
      |> packs(:box, :unpaid)
      |> assert_refused()
      |> bought(:held, mug: 1)
      |> act("holds", &MishkaCommerce.hold_order(now(&1, :held), "Look at it", as(&1)))
      |> assert_ok()
      |> packs(:box, :held)
      |> assert_refused()
    end

    test "is where its parcels are once it is released" do
      kiln()
      |> bought(:order, mug: 1)
      |> packs(:box, :order)
      |> act("holds", &MishkaCommerce.hold_order(now(&1, :order), "Look at it", as(&1)))
      |> does(:hand_over, :box)
      |> assert_refused()
      |> heard(:box, [[kind: :moving]])
      |> assert_parcel(:box, :on_its_way)
      |> assert_at(:order, "packed")
      |> assert_stock(:mug, on_shelf: 9, held: 0)
      |> act("releases", &MishkaCommerce.release_order(now(&1, :order), as(&1)))
      |> assert_ok()
      |> assert_at(:order, "shipped")
    end

    test "that ends opens its parcels that did not leave" do
      world = kiln() |> bought(:order, [mug: 2], paid: false)

      Ash.Seed.update!(now(world, :order), %{
        goes_on_unpaid_at: DateTime.utc_now(),
        payment_state: :part_paid
      })

      world
      |> packs(:box, :order)
      |> assert_ok()
      |> person(:owner)
      |> act("cancels", &MishkaCommerce.cancel_order(now(&1, :order), as(&1)))
      |> assert_ok()
      |> assert_parcel(:box, :opened)
      |> assert_stock(:mug, on_shelf: 10, held: 0)
      |> assert_adds_up()
    end
  end

  describe "an order the buyer fetches" do
    test "is handed over with the code of its parcel, and takes no courier" do
      world =
        kiln()
        |> bought(:order, [mug: 1], delivery: @pickup)
        |> packs(:box, :order)
        |> assert_ok()
        |> assert_at(:order, "packed")
        |> does(:hand_over, :box)
        |> assert_refused()
        |> does(:track, :box, %{carrier_name: "Post", tracking_number: "1"})
        |> assert_refused()

      assert %{way: :pickup, code: <<_::binary-4>> = code} = parcel(world, :box)
      wrong = if code == "0000", do: "1111", else: "0000"

      world
      |> does(:give, :box, %{code: wrong})
      |> assert_refused()
      |> does(:give, :box, %{code: " " <> code})
      |> assert_ok()
      |> assert_parcel(:box, :delivered)
      |> assert_at(:order, "delivered")
      |> assert_stock(:mug, on_shelf: 9, held: 0)
    end
  end

  test "an order the buyer took along in the shop leaves the shelf once it is paid, with no parcel" do
    world = kiln() |> bought(:order, [mug: 2], delivery: nil, ship_to: nil)
    assert now(world, :order).stage == :delivered
    assert parcels(world, :order) == []
    world |> assert_stock(:mug, on_shelf: 8, held: 0) |> assert_adds_up()
  end

  test "a test order takes nothing off the shelf" do
    world = kiln() |> bought(:order, mug: 1)
    Ash.Seed.update!(now(world, :order), %{test: true})

    world
    |> packs(:box, :order)
    |> does(:hand_over, :box)
    |> assert_ok()
    |> assert_stock(:mug, on_shelf: 10, held: 1)
  end

  test "the parcels of a store are nobody else's" do
    world = kiln() |> bought(:order, mug: 1) |> packs(:box, :order)

    world
    |> store(:matcha)
    |> person(:packer)
    |> act("opens a parcel of another store", fn other ->
      Ash.update(thing(world, :box), %{}, [action: :open] ++ as(other))
    end)
    |> assert_forbidden()
  end
end
