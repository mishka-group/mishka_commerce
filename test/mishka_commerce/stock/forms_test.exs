# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.FormsTest do
  @moduledoc "The two forms of the Stock page that keep nothing themselves, sent by hand."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock

  alias MishkaCommerce.Stock.{LowFromForm, MoveForm}
  alias MishkaCommerce.Test.World

  setup do
    world = world() |> store(:kiln) |> live(:mug) |> stocked(:mug, 9) |> place(:room)
    %{world: world, room: World.thing(world, :room).id, shop: shop(world).id}
  end

  defp sent(form, values, world), do: Ash.create(form, values, as(world))

  defp move(world, from, to, units, variant \\ nil) do
    id = variant || shelf(world, :mug).id
    sent(MoveForm, %{variant_id: id, from_id: from, to_id: to, units: units}, world)
  end

  test "whoever keeps the stock may, whoever keeps the catalogue alone may not", context do
    %{world: world, room: room, shop: shop} = context
    low = %{variant_id: shelf(world, :mug).id, low_from: 7}

    reader = person(world, :reader, ["admin:dashboard:commerce:catalogue"])
    assert {:error, %Ash.Error.Forbidden{}} = sent(LowFromForm, low, reader)
    assert {:error, %Ash.Error.Forbidden{}} = move(reader, shop, room, 2)

    keeper = person(world, :keeper, ["admin:dashboard:commerce:stock"])
    assert {:ok, _low} = sent(LowFromForm, low, keeper)
    assert {:ok, _move} = move(keeper, shop, room, 2)
    assert %{low_from: 7} = shelf(world, :mug)
    assert_adds_up(world)
  end

  test "a move names two places of the store, and no more than the first has", context do
    %{world: world, room: room, shop: shop} = context
    world = person(world, :owner)

    assert {:error, %Ash.Error.Invalid{}} = move(world, shop, shop, 1)
    assert {:error, %Ash.Error.Invalid{}} = move(world, room, shop, 1)
    assert {:error, %Ash.Error.Invalid{}} = move(world, shop, room, 10)

    other = world() |> store(:tea) |> live(:cup) |> stocked(:cup, 3)
    assert {:error, %Ash.Error.Invalid{}} = move(world, shop, shop(other).id, 1)
    assert {:error, %Ash.Error.Invalid{}} = move(world, shop, room, 1, shelf(other, :cup).id)
    assert_stock(world, :mug, on_shelf: 9)
    assert_adds_up(other)
  end
end
