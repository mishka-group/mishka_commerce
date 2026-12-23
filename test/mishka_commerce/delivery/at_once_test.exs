# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.AtOnceTest do
  # No sandbox: each person has a connection of their own, and what they do is committed.
  #
  # The one who locks a row for others must have the event log first, or each waits for what the other has. Who read a
  # row before somebody saved it is told so, and that is the only no there is. The change starts a little later each
  # round, to meet the lock at every step.
  use ExUnit.Case, async: false

  import MishkaCommerce.Test.Delivery
  import MishkaCommerce.Test.World

  alias Ash.Error.Changes.StaleRecord
  alias Ash.Error.Invalid
  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Test.AtOnce

  @people 6
  @rounds 36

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

  describe "one changes a row while another holds it for theirs, and nobody waits for the other:" do
    defp both(world, name, holds, change) do
      for round <- 1..@rounds, now = refresh(world, name) do
        answers =
          AtOnce.run(4, fn
            n when n in [1, 2] ->
              holds.(n, round, now)

            n ->
              Process.sleep(rem(round, 12))
              change.(thing(now, name), %{name: "Name #{round}#{n}"}, as(world))
          end)

        assert Enum.any?(answers, &match?({:ok, _row}, &1))
        assert Enum.reject(answers, &(match?({:ok, _row}, &1) or late?(&1))) == []
      end
    end

    defp late?({:error, %Invalid{errors: [%StaleRecord{}]}}), do: true
    defp late?(_answer), do: false

    test "the usual box" do
      AtOnce.committed(fn ->
        world = world() |> store(:kiln) |> person(:owner) |> box(:one, 100) |> box(:two, 200)

        holds = fn n, _round, now ->
          now |> refresh(:two) |> thing(Enum.at([:one, :two], n - 1)) |> usual(world)
        end

        both(world, :one, holds, &MishkaCommerce.update_box/3)
        assert [_one] = Enum.filter(MishkaCommerce.list_boxes!(as(world)), & &1.usual)
      end)
    end

    defp usual(box, world), do: MishkaCommerce.make_box_usual(box, as(world))

    test "a pickup place" do
      AtOnce.committed(fn ->
        world = world() |> store(:kiln) |> person(:owner) |> pickup(:one) |> pickup(:two)

        holds = fn
          1, _round, now ->
            two = now |> refresh(:two) |> thing(:two)
            gone = MishkaCommerce.remove_pickup_point!(two, as(world))
            MishkaCommerce.restore_pickup_point(gone, as(world))

          2, round, now ->
            changes = %{hours: "From #{round}"}
            MishkaCommerce.update_pickup_point(thing(now, :one), changes, as(world))
        end

        both(world, :one, holds, &MishkaCommerce.update_pickup_point/3)
        assert [_one, _two] = MishkaCommerce.list_pickup_points!(as(world))
      end)
    end

    test "a zone" do
      AtOnce.committed(fn ->
        world =
          world()
          |> store(:kiln)
          |> person(:owner)
          |> zone(:one, ["FR", "DE"])
          |> zone(:two, ["ES", "IT"])

        holds = fn n, round, now ->
          code = Enum.at(["FR", "ES"], n - 1)
          to = Enum.at([:one, :two], rem(round + n, 2))
          MishkaCommerce.take_country_in(now |> refresh(:two) |> thing(to), code, as(world))
        end

        both(world, :one, holds, &MishkaCommerce.rename_shipping_zone/3)
        assert map_size(Delivery.held(site_id(world))) == 4
      end)
    end
  end
end
