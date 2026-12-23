# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.LimitedTest do
  @moduledoc """
  A discount for some products or collections: what the seller may name, and what a cart gets of it. A
  line names its product alone, as the caller does.
  """

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers
  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Offers

  alias MishkaCommerce.Offers
  alias MishkaCommerce.Offers.Discount

  setup do
    world =
      world()
      |> store(:kiln)
      |> person(:owner)
      |> customer(:mara)
      |> live(:mug, price: 2_000)
      |> live(:bowl, price: 9_000)
      |> collection(:table, products: [:mug])
      |> collection(:dear, rules: [{"price", "over", 5_000}])

    %{world: world}
  end

  defp lines(world) do
    [
      %{id: "mug", unit_minor: 2_000, quantity: 1, product_id: thing(world, :mug).id},
      %{id: "bowl", unit_minor: 9_000, quantity: 1, product_id: thing(world, :bowl).id}
    ]
  end

  defp off(world, code), do: price(world, code, by: :mara, cart: [lines: lines(world)]).off_minor

  test "takes off what is in the collection, by hand or by a rule", %{world: world} do
    world =
      world
      |> discount(:by_hand, code: "TABLE10", collection_ids: [thing(world, :table).id])
      |> discount(:by_rule, code: "DEAR10", collection_ids: [thing(world, :dear).id])
      |> discount(:one, code: "MUG10", product_ids: [thing(world, :mug).id])

    assert off(world, "TABLE10") == 200
    assert off(world, "DEAR10") == 900
    assert off(world, "MUG10") == 200
  end

  test "is refused at the order when the product left the collection meanwhile", %{world: world} do
    table = thing(world, :table)
    world = discount(world, :by_hand, code: "TABLE10", collection_ids: [table.id])
    cart = [lines: lines(world)]
    priced = price(world, "TABLE10", by: :mara, cart: cart)
    assert {:ok, _order} = order(priced, thing(world, :mara), cart(world, cart))

    MishkaCommerce.take_from_collection!(table, thing(world, :mug).id, as(world))
    assert {:refuse, _sentence} = order(priced, thing(world, :mara), cart(world, cart))
  end

  test "gives nothing once its collection is deleted, and can still be changed", %{world: world} do
    table = thing(world, :table)
    world = discount(world, :by_hand, code: "TABLE10", collection_ids: [table.id])
    MishkaCommerce.remove_collection!(table, as(world))

    assert off(world, "TABLE10") == 0

    assert %{percent: 20} =
             MishkaCommerce.update_discount!(thing(world, :by_hand), %{percent: 20}, as(world))
  end

  test "names no collection and no product of another store", %{world: world} do
    other =
      world
      |> store(:matcha)
      |> person(:owner)
      |> live(:whisk)
      |> collection(:tea, products: [:whisk])

    for {field, name} <- [collection_ids: :tea, product_ids: :whisk] do
      facts =
        %{name: "Mine", kind: "percent", percent: 10} |> Map.put(field, [thing(other, name).id])

      assert {:error, error} = Ash.create(Discount, facts, as(world))
      assert [%{field: ^field}] = Ash.Error.to_error_class(error).errors
    end
  end

  test "the seller's own try counts the collections too", %{world: world} do
    world = discount(world, :by_hand, code: "TABLE10", collection_ids: [thing(world, :table).id])
    cart = cart(world, lines: lines(world))
    assert Offers.try_out(cart, thing(world, :by_hand)).off_minor == 200
  end
end
