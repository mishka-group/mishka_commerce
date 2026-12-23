# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.CollectionAtOnceTest do
  # No sandbox: each person has a connection of their own, and what they do is committed.
  use ExUnit.Case, async: false

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Catalogue.CollectionItem
  alias MishkaCommerce.Test.AtOnce

  @products [:mug, :bowl, :vase, :cup, :plate, :jug]

  defp ready(products),
    do:
      Enum.reduce(@products, world() |> store(:kiln) |> person(:owner), &live(&2, &1))
      |> collection(:table, products: products)

  defp places(world) do
    CollectionItem
    |> Ash.read!(tenant: site_id(world), authorize?: false)
    |> Enum.map(& &1.position)
    |> Enum.sort()
  end

  test "six people add a product each: all are in it, each at a place of its own" do
    AtOnce.committed(fn ->
      world = ready([])

      answers =
        AtOnce.run(6, fn n ->
          %{id: id} = thing(world, Enum.at(@products, n - 1))
          MishkaCommerce.add_to_collection(thing(world, :table), [id], as(world))
        end)

      assert Enum.all?(answers, &match?({:ok, _}, &1))
      assert world |> contents(:table) |> Enum.sort() == Enum.sort(@products)
      assert places(world) == Enum.to_list(1..6)
    end)
  end

  test "six people move, take out and add at once: nothing is lost and no two have one place" do
    AtOnce.committed(fn ->
      world = ready(@products -- [:jug])
      id = &thing(world, &1).id
      table = thing(world, :table)

      AtOnce.run(6, fn
        1 ->
          MishkaCommerce.take_from_collection!(table, id.(:plate), as(world))

        2 ->
          MishkaCommerce.add_to_collection!(table, [id.(:jug)], %{at: 0}, as(world))

        n ->
          MishkaCommerce.place_in_collection!(
            table,
            id.(Enum.at(@products, n - 3)),
            6 - n,
            as(world)
          )
      end)

      assert world |> contents(:table) |> Enum.sort() == Enum.sort(@products -- [:plate])
      assert places(world) == Enum.uniq(places(world))
    end)
  end

  test "two people add a rule each: both are kept" do
    AtOnce.committed(fn ->
      world = collection(ready([]), :cheap, rules: [{"price", "under", 5000}])

      AtOnce.run(2, fn n ->
        MishkaCommerce.add_collection_rule!(
          thing(world, :cheap),
          rules(world, [{"type", "is", "T#{n}"}]),
          as(world)
        )
      end)

      assert length(refresh(world, :cheap).things.cheap.rules) == 3
    end)
  end

  test "three collections are moved at once: the menu has one order" do
    AtOnce.committed(fn ->
      names = [:one, :two, :three]
      world = Enum.reduce(names, ready([]), &collection(&2, &1, in_menu: true))

      AtOnce.run(3, fn n ->
        MishkaCommerce.move_collection_in_menu!(
          thing(world, Enum.at(names, n - 1)),
          3 - n,
          as(world)
        )
      end)

      menu = MishkaCommerce.public_menu_collections!(tenant: site_id(world))
      assert Enum.map(menu, & &1.menu_position) == [1, 2, 3]
    end)
  end

  test "a collection is moved, filled and shown at once, and nobody waits for the other" do
    AtOnce.committed(fn ->
      world =
        [:mug] |> ready() |> collection(:one, in_menu: true) |> collection(:two, in_menu: true)

      one = thing(world, :one)

      for round <- 1..5 do
        AtOnce.run(4, fn
          1 ->
            MishkaCommerce.move_collection_in_menu!(one, rem(round, 2), as(world))

          2 ->
            shows(world, one)

          3 ->
            shows(world, thing(world, :table))

          4 ->
            MishkaCommerce.add_to_collection!(
              thing(world, :table),
              [thing(world, :bowl).id],
              as(world)
            )
        end)
      end

      assert world |> contents(:table) |> Enum.sort() == [:bowl, :mug]
    end)
  end

  defp shows(world, collection),
    do: Ash.update!(collection, %{on_home: true}, [action: :show] ++ as(world))
end
