# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.ParcelsAtOnceTest do
  use ExUnit.Case, async: false

  import MishkaCommerce.Test.{Catalogue, Parcels, Sales, World}
  import MishkaCommerce.Test.Stock, only: [assert_adds_up: 1, assert_stock: 3, stocked: 3]

  alias MishkaCommerce.Delivery.Tracking
  alias MishkaCommerce.Test.AtOnce

  defp order(world) do
    line = %{
      reference: "mug",
      name: "Mug",
      quantity: 2,
      variant_id: variant(world, :mug).id,
      unit: "25.00",
      total: "50.00"
    }

    sold(world, :order, lines: [line])
  end

  defp kiln,
    do: world() |> store(:kiln) |> person(:owner) |> live(:mug) |> stocked(:mug, 5) |> order()

  test "two who pack one order make one parcel" do
    AtOnce.committed(fn ->
      world = kiln()
      %{id: id} = thing(world, :order)
      answers = AtOnce.run(4, fn _n -> MishkaCommerce.pack_order(id, %{}, as(world)) end)

      assert Enum.count(answers, &match?({:ok, _parcel}, &1)) == 1
      assert [%{lines: [%{quantity: 2}]}] = parcels(world, :order)
      assert_at(world, :order, "packed")
    end)
  end

  test "two who hand one parcel over and a courier who scans it take the pieces once" do
    AtOnce.committed(fn ->
      world = packs(kiln(), :box, :order)
      box = parcel(world, :box)
      scan = %{key: "one", kind: :picked_up, at: DateTime.utc_now()}

      AtOnce.run(4, fn
        n when n < 3 -> MishkaCommerce.hand_parcel_over(box, as(world))
        _n -> Tracking.write(box, [scan])
      end)

      world
      |> assert_parcel(:box, :on_its_way)
      |> assert_at(:order, "shipped")
      |> assert_stock(:mug, on_shelf: 3, held: 0)
      |> assert_adds_up()

      assert Enum.count(parcel(world, :box).scans, &(&1.by == :courier)) == 1
    end)
  end
end
