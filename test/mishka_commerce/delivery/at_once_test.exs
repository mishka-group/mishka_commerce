# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.AtOnceTest do
  # No sandbox: each person has a connection of their own, and what they do is committed.
  use ExUnit.Case, async: false

  import MishkaCommerce.Test.Delivery
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Test.AtOnce

  @people 6

  defp done(answers), do: Enum.count(answers, &match?({:ok, _row}, &1))

  defp countries(world, name) do
    id = thing(world, name).id
    Enum.sort(for {code, %{id: ^id}} <- Delivery.held(site_id(world)), do: code)
  end

  test "six people who take one country at once: it is in one zone" do
    AtOnce.committed(fn ->
      world = world() |> store(:kiln) |> person(:owner)

      answers =
        AtOnce.run(@people, fn n ->
          MishkaCommerce.create_shipping_zone(
            %{name: "Zone #{n}", countries: ["FR", "DE"]},
            as(world)
          )
        end)

      assert done(answers) == 1
      assert [_one] = MishkaCommerce.list_shipping_zones!(as(world))
      assert map_size(Delivery.held(site_id(world))) == 2
    end)
  end

  test "two who move a country each way leave no zone empty" do
    AtOnce.committed(fn ->
      world =
        world()
        |> store(:kiln)
        |> person(:owner)
        |> zone(:one, ["FR", "DE"])
        |> zone(:two, ["ES", "IT"])

      moves = [{:two, "FR"}, {:two, "DE"}, {:one, "ES"}, {:one, "IT"}]

      AtOnce.run(4, fn n ->
        {name, code} = Enum.at(moves, n - 1)
        MishkaCommerce.take_country_in(thing(world, name), code, as(world))
      end)

      {one, two} = {countries(world, :one), countries(world, :two)}
      assert one != [] and two != []
      assert Enum.sort(one ++ two) == ["DE", "ES", "FR", "IT"]
    end)
  end

  test "two who let the last two countries go leave one" do
    AtOnce.committed(fn ->
      world = world() |> store(:kiln) |> person(:owner) |> zone(:one, ["FR", "DE"])

      answers =
        AtOnce.run(2, fn n ->
          MishkaCommerce.let_country_out(
            thing(world, :one),
            Enum.at(["FR", "DE"], n - 1),
            as(world)
          )
        end)

      assert done(answers) == 1
      assert [_left] = countries(world, :one)
    end)
  end

  test "a deleted zone comes back, or another one has the country, never both" do
    AtOnce.committed(fn ->
      world =
        world() |> store(:kiln) |> person(:owner) |> zone(:one, ["FR"]) |> zone(:two, ["DE"])

      gone = MishkaCommerce.remove_shipping_zone!(thing(world, :one), as(world))

      answers =
        AtOnce.run(2, fn
          1 -> MishkaCommerce.restore_shipping_zone(gone, as(world))
          2 -> MishkaCommerce.take_country_in(thing(world, :two), "FR", as(world))
        end)

      assert done(answers) == 1
    end)
  end

  test "two who delete the last two pickup places leave one, and one box is the usual one" do
    AtOnce.committed(fn ->
      world = world() |> store(:kiln) |> person(:owner) |> pickup(:one) |> pickup(:two)
      world = world |> box(:first, 100) |> box(:second, 200) |> box(:third, 300)

      places =
        AtOnce.run(2, fn n ->
          MishkaCommerce.remove_pickup_point(
            thing(world, Enum.at([:one, :two], n - 1)),
            as(world)
          )
        end)

      assert done(places) == 1

      AtOnce.run(2, fn n ->
        MishkaCommerce.make_box_usual(thing(world, Enum.at([:second, :third], n - 1)), as(world))
      end)

      assert [_one] = Enum.filter(MishkaCommerce.list_boxes!(as(world)), & &1.usual)
    end)
  end
end
