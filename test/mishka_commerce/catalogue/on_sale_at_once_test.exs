# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.OnSaleAtOnceTest do
  # No sandbox: each person has a connection of their own, and what they do is committed.
  use ExUnit.Case, async: false

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Stock
  alias MishkaCommerce.Test.AtOnce

  @glazes ["Oat", "Moss", "Sand", "Rust"]

  defp sold_out?(world, name) do
    %{id: id} = thing(world, name)
    Ash.get!(Product, id, tenant: site_id(world), authorize?: false).sold_out
  end

  defp mug(n), do: {:mug, %{"Glaze" => Enum.at(@glazes, n - 1)}}

  defp shop do
    world = world() |> store(:kiln) |> person(:owner)
    world = live(world, :mug, options: [%{name: "Glaze", values: @glazes}])
    Enum.reduce(1..4, world, &stocked(&2, mug(&1), 1))
  end

  test "four people take the last of a variant each: the product is sold out, and back with them" do
    AtOnce.committed(fn ->
      world = shop()

      for _round <- 1..5 do
        answers = AtOnce.run(4, &hold(world, :"cart#{&1}", [{mug(&1), 1}]))
        assert Enum.all?(answers, &match?({:ok, _hold}, &1))
        assert sold_out?(world, :mug)
        assert_adds_up(world)

        AtOnce.run(4, &Stock.release(site_id(world), cart: id(world, :"cart#{&1}")))
        refute sold_out?(world, :mug)
        assert_adds_up(world)
      end
    end)
  end

  test "orders of two products, taken, canceled and counted in every order, meet no deadlock" do
    AtOnce.committed(fn ->
      world = shop() |> live(:whisk) |> live(:bowl) |> stocked(:whisk, 3) |> stocked(:bowl, 3)
      world = live(world, :box, parts: [whisk: 1, bowl: 1], price: 3000)
      opts = [tenant: site_id(world), authorize?: false]

      rows = fn units ->
        for name <- [:whisk, :bowl], do: %{id: shelf(world, name).id, units: units}
      end

      for round <- 1..5 do
        AtOnce.run(4, fn
          1 -> take(world, :"one#{round}", whisk: 1, bowl: 1)
          2 -> take(world, :"two#{round}", bowl: 1, box: 1)
          3 -> take(world, :"three#{round}", box: 1, whisk: 1)
          4 -> Stock.count(rows.(3 + round), opts)
        end)

        assert_adds_up(world)

        AtOnce.run(3, fn n ->
          cart = Enum.at([:"one#{round}", :"two#{round}", :"three#{round}"], n - 1)
          assert :ok = Stock.release(site_id(world), order: id(world, {:order, cart}))
        end)

        assert_adds_up(world)
      end
    end)
  end

  test "a set is made of a part while its last units are bought" do
    AtOnce.committed(fn ->
      world = shop() |> live(:whisk) |> stocked(:whisk, 1)

      for round <- 1..5 do
        world = live(world, :"box#{round}", parts: [{mug(1), 1}], price: 3000)
        parts = [%{part_variant_id: variant(world, :whisk).id, quantity: 1}]

        AtOnce.run(2, fn
          1 -> {:ok, _set} = save(world, :"box#{round}", %{content: %{parts: parts}})
          2 -> {:ok, _hold} = hold(world, :ana, whisk: 1)
        end)

        assert sold_out?(world, :"box#{round}")
        assert_adds_up(world)
        :ok = Stock.release(site_id(world), cart: id(world, :ana))
      end
    end)
  end
end
