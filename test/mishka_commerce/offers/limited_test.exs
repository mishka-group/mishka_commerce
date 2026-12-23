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

  alias MishkaCommerce.Amount
  alias MishkaCommerce.{Offers, Test}
  alias MishkaCommerce.Offers.{Discount, Figures}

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
      %{id: "mug", unit: "20.00", quantity: 1, product_id: thing(world, :mug).id},
      %{id: "bowl", unit: "90.00", quantity: 1, product_id: thing(world, :bowl).id}
    ]
  end

  defp off(world, code),
    do: Amount.plain(price(world, code, by: :mara, cart: [lines: lines(world)]).off)

  test "takes off what is in the collection, by hand or by a rule", %{world: world} do
    world =
      world
      |> discount(:by_hand, code: "TABLE10", collection_ids: [thing(world, :table).id])
      |> discount(:by_rule, code: "DEAR10", collection_ids: [thing(world, :dear).id])
      |> discount(:one, code: "MUG10", product_ids: [thing(world, :mug).id])

    assert off(world, "TABLE10") == "2.00"
    assert off(world, "DEAR10") == "9.00"
    assert off(world, "MUG10") == "2.00"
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

    assert off(world, "TABLE10") == "0.00"

    assert %{percent: 20} =
             MishkaCommerce.update_discount!(thing(world, :by_hand), %{percent: 20}, as(world))
  end

  describe "once all it was for is deleted" do
    defp emptied(world, :collection_ids = field) do
      world = discount(world, :sale, code: "SALE10") |> narrowed(field, :table)
      MishkaCommerce.remove_collection!(thing(world, :table), as(world))
      again(world, :sale)
    end

    defp emptied(world, :product_ids = field) do
      world = discount(world, :sale, code: "SALE10") |> narrowed(field, :bowl)
      MishkaCommerce.delete_product!(thing(world, :bowl), as(world))
      again(world, :sale)
    end

    defp emptied(world, :segment_id) do
      world = segment(world, :studios, [{"tag", "has", "Studio"}])
      facts = [code: "SALE10", segment_id: thing(world, :studios).id]
      world = discount(world, :sale, facts)
      sale = MishkaCommerce.pause_discount!(thing(world, :sale), as(world))
      removed = MishkaCommerce.remove_discount!(sale, as(world))
      MishkaCommerce.remove_segment!(thing(world, :studios), as(world))
      restored = MishkaCommerce.restore_discount!(removed, as(world))
      MishkaCommerce.resume_discount!(restored, as(world))
      again(world, :sale)
    end

    defp narrowed(world, field, name) do
      MishkaCommerce.update_discount!(
        thing(world, :sale),
        %{field => [thing(world, name).id]},
        as(world)
      )

      again(world, :sale)
    end

    defp saves(world, facts) do
      sale = world |> again(:sale) |> thing(:sale)
      MishkaCommerce.update_discount(sale, facts, as(world))
    end

    defp refused({:error, error}, field) do
      assert [%{field: ^field, message: sentence}] = Ash.Error.to_error_class(error).errors
      sentence
    end

    for {field, none, on_purpose} <- [
          {:collection_ids, [], :for_everything},
          {:product_ids, [], :for_everything},
          {:segment_id, nil, :for_everybody}
        ] do
      test "by its #{field} it is for nothing, not for everything", %{world: world} do
        field = unquote(field)
        world = emptied(world, field)

        assert %{state: :idle} = thing(world, :sale)
        assert off(world, "SALE10") == "0.00"

        assert world |> saves(%{field => unquote(none)}) |> refused(field) =~ "is deleted"
        assert {:ok, %{percent: 20}} = saves(world, %{percent: 20})
        assert %{state: :idle} = world |> again(:sale) |> thing(:sale)

        assert {:ok, sale} = saves(world, %{unquote(on_purpose) => true})
        assert Map.fetch!(sale, field) == unquote(none)
        assert %{state: :on} = world |> again(:sale) |> thing(:sale)
        assert off(world, "SALE10") > 0
      end
    end

    test "it gives again with something else picked", %{world: world} do
      world = emptied(world, :collection_ids)
      assert {:ok, _sale} = saves(world, %{collection_ids: [thing(world, :dear).id]})
      assert %{state: :on} = world |> again(:sale) |> thing(:sale)
    end

    test "what is still there can be let go for everything", %{world: world} do
      world = world |> discount(:sale, code: "SALE10") |> narrowed(:collection_ids, :table)
      assert {:ok, %{collection_ids: []}} = saves(world, %{collection_ids: []})
    end

    test "it is not counted as one that works, for a store and for a master", %{world: world} do
      world = world |> emptied(:collection_ids) |> discount(:other)

      assert %{on: 1, idle: 1} = Figures.numbers(as(world)[:actor]).states
      assert %{on: on, idle: idle} = Figures.numbers(Test.actor(nil, :master)).states
      assert on >= 1 and idle >= 1
    end
  end

  test "a collection says how many discounts are for it alone", %{world: world} do
    table = thing(world, :table).id
    both = [table, thing(world, :dear).id]

    world =
      world
      |> discount(:mine, collection_ids: [table])
      |> discount(:draft, collection_ids: [table], start: :draft)
      |> discount(:both, collection_ids: both)
      |> discount(:mug_too, collection_ids: [table], product_ids: [thing(world, :mug).id])

    assert Offers.only_for(thing(world, :table)) == 2
    MishkaCommerce.remove_collection!(thing(world, :dear), as(world))
    assert Offers.only_for(thing(world, :table)) == 3
    assert Offers.only_for(thing(world, :mug)) == 0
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
    assert Amount.plain(Offers.try_out(cart, thing(world, :by_hand)).off) == "2.00"
  end
end
