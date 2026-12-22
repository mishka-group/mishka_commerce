# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.EditingTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue

  alias Ecto.Adapters.SQL
  alias MishkaCommerce.Catalogue
  alias MishkaCommerce.Catalogue.{KeptEdit, Kinds, Product}
  alias MishkaCommerce.Repo
  alias MishkaCommerce.Test.Kinds.Voucher

  defp shop, do: world() |> store(:kiln) |> person(:owner)

  defp keep(world, name, line) do
    MishkaCommerce.keep_edit!(
      %{product_id: name && thing(world, name).id, params: %{"line" => line}, version: 1},
      as(world)
    )
  end

  defp kept(world, name \\ nil),
    do: MishkaCommerce.kept_edit!(name && thing(world, name).id, as(world))

  describe "what a person has not saved" do
    test "is one for a person and a product, written over as they type" do
      world = draft(shop(), :mug)
      keep(world, :mug, "One")
      keep(world, :mug, "One two")
      keep(world, nil, "A new one")

      assert %{params: %{"line" => "One two"}, version: 1} = kept(world, :mug)
      assert %{params: %{"line" => "A new one"}, product_id: nil} = kept(world)

      assert :ok = MishkaCommerce.throw_edit_away(kept(world), as(world))
      assert kept(world) == nil
    end

    test "is read by nobody else, a store beside it and its own colleagues included" do
      world = draft(shop(), :mug)
      mine = keep(world, :mug, "Mine")

      colleague = person(world, :colleague, ["admin:dashboard:commerce:catalogue"])
      assert kept(colleague, :mug) == nil
      assert {:error, _refused} = MishkaCommerce.throw_edit_away(mine, as(colleague))

      beside = world |> store(:paper) |> person(:owner)
      assert MishkaCommerce.kept_edit!(mine.product_id, as(beside)) == nil
      assert Ash.read!(KeptEdit, as(beside)) == []
    end

    test "is of a product of the store, and of no other's" do
      world = draft(shop(), :mug)
      mug = thing(world, :mug).id
      beside = world |> store(:paper) |> person(:owner)

      for id <- [mug, Ash.UUIDv7.generate()] do
        assert {:error, %Ash.Error.Invalid{}} =
                 MishkaCommerce.keep_edit(%{product_id: id, params: %{}}, as(beside))
      end
    end

    test "goes after thirty days, and with its product" do
      world = shop() |> draft(:mug) |> draft(:bowl)
      keep(world, nil, "Old")
      keep(world, :mug, "New")

      old =
        "UPDATE mishka_commerce_kept_edits SET updated_at = now() - interval '31 days' WHERE product_id IS NULL"

      SQL.query!(Repo, old, [])

      AshOban.Test.schedule_and_run_triggers({KeptEdit, :forget})
      assert kept(world) == nil
      assert %{params: %{"line" => "New"}} = kept(world, :mug)

      :ok = MishkaCommerce.delete_product(thing(world, :mug), as(world))
      assert Ash.read!(KeptEdit, as(world)) == []
    end
  end

  test "a save takes a product off the site in the same write" do
    world = live(shop(), :mug)

    saved =
      MishkaCommerce.update_product!(
        thing(world, :mug),
        %{type: "Cups", goes_to: :hidden},
        as(world)
      )

    assert %{status: :hidden, type: "Cups"} = saved

    assert {:error, _refused} = MishkaCommerce.update_product(saved, %{goes_to: :live}, as(world))
  end

  test "after its save a product has its first units counted, and goes live when it can" do
    world = draft(shop(), :mug)
    [%{option_values: values}] = variants(world, :mug)
    todo = %{stock: %{values => 12}, live?: true}

    assert %{stock: :done, live: :done, product: %{status: :live}} =
             Catalogue.finish(thing(world, :mug), todo, as(world))

    bare = MishkaCommerce.create_product!(%{content: %{texts: [words(world, :bare)]}}, as(world))

    assert %{stock: :not_asked, live: {:refused, _why}, product: %{status: :draft}} =
             Catalogue.finish(bare, %{stock: %{}, live?: true}, as(world))
  end

  test "the editor reads the kinds a store has, and the settings of each" do
    world = plug_in(shop(), Voucher)
    site_id = site_id(world)

    assert [{"physical", _goods, _why}, {"voucher", "Voucher", _summary}] = Kinds.choices(site_id)
    assert Kinds.section("voucher", :product, site_id) == Voucher.Fields
    assert Kinds.section("voucher", :variant, site_id) == nil
    assert Kinds.section("physical", :product, site_id) == nil
  end

  test "the product as the editor reads it is whole" do
    world = draft(shop(), :mug, type: "Cups")
    whole = Product |> Ash.Query.for_read(:whole, %{}, as(world)) |> Ash.read_one!()
    assert [_text] = whole.texts
    assert [%{price_minor: 2000}] = whole.variants
    assert Ash.load!(whole, :known_as, as(world)).known_as =~ "cups"
  end
end
