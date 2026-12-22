# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.VisitorTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue

  alias MishkaCommerce.Catalogue.{Product, Variant}

  @cost [%{price_minor: 2000, cost_minor: 700, low_from: 3}]

  defp shop do
    world()
    |> store(:kiln)
    |> live(:mug, variants: @cost)
    |> draft(:draft, variants: @cost)
    |> live(:hidden, variants: @cost)
    |> live(:archived, variants: @cost)
    |> person(:owner)
    |> act("hides one", &MishkaCommerce.hide_product(thing(&1, :hidden), as(&1)))
    |> act("archives one", &MishkaCommerce.archive_product(thing(&1, :archived), as(&1)))
  end

  # Everybody who may not see the catalogue of this store.
  defp strangers(world) do
    elsewhere = world |> store(:tea) |> person(:owner) |> person()
    here = world |> store(:kiln) |> person(:packer) |> person()
    [nil, here, elsewhere]
  end

  test "only a live product is seen, by a list, an id, an address and a variant" do
    world = shop()
    names = [:mug, :draft, :hidden, :archived]
    ids = Enum.map(names, &variant(world, &1).id)

    for who <- strangers(world), opts = [tenant: site_id(world), actor: who] do
      assert [%{id: id}] = MishkaCommerce.public_products!(opts)
      assert id == thing(world, :mug).id

      assert [%{product_id: ^id}] = MishkaCommerce.public_variants!(ids, opts)

      for name <- names do
        [%{slug: slug}] = read(world, name, :texts)
        quiet = [{:not_found_error?, false} | opts]
        seen? = name == :mug

        assert seen? == (MishkaCommerce.public_product!(thing(world, name).id, quiet) != nil)
        assert seen? == (MishkaCommerce.public_product_text!("en", slug, quiet) != nil)
      end
    end
  end

  test "a visitor may not use the admin's reads, nor reach the parts through them" do
    world = shop()

    for who <- strangers(world), opts = [tenant: site_id(world), actor: who] do
      assert MishkaCommerce.list_products!(opts) == []
      assert MishkaCommerce.list_variants!(opts) == []

      assert [%{variants: [], texts: [], photos: []}] =
               MishkaCommerce.public_products!([load: [:variants, :texts, :photos]] ++ opts)
    end
  end

  test "a cost, a low mark and what a kind keeps never reach them, however the variant is read" do
    world = shop()
    id = variant(world, :mug).id

    for who <- strangers(world), opts = [tenant: site_id(world), actor: who] do
      [plain] = MishkaCommerce.public_variants!([id], opts)

      asked =
        Variant
        |> Ash.Query.for_read(:public_read, %{}, opts)
        |> Ash.Query.ensure_selected([:cost_minor, :low_from, :kind_data])
        |> Ash.read_one!()

      [%{public_variants: [through]}] =
        MishkaCommerce.public_products!([load: [:public_variants]] ++ opts)

      for variant <- [plain, asked, through], field <- [:cost_minor, :low_from, :kind_data] do
        assert %struct{} = Map.fetch!(variant, field)
        assert struct in [Ash.ForbiddenField, Ash.NotLoaded]
      end

      assert plain.price_minor == 2000

      assert [] =
               Variant
               |> Ash.Query.for_read(:public_read, %{}, opts)
               |> Ash.Query.filter_input(%{cost_minor: %{gt: 1}})
               |> Ash.read!()

      dear = fn through ->
        Product
        |> Ash.Query.for_read(:public_read, %{}, opts)
        |> Ash.Query.filter_input(%{through => %{cost_minor: %{gt: 1}}})
        |> Ash.read()
      end

      assert {:ok, []} = dear.(:variants)
      assert {:error, %Ash.Error.Invalid{}} = dear.(:public_variants)
    end

    owner = world |> person(:owner) |> as()

    assert [%{cost_minor: 700}] =
             Enum.filter(MishkaCommerce.list_variants!(owner), &(&1.id == id))
  end

  test "a visitor reads the live words, the photos and the parts of a live set, and no draft beside it" do
    world = live(shop(), :box, parts: [mug: 2])

    world =
      world
      |> person(:owner)
      |> act("chooses", fn world ->
        ids = for name <- [:mug, :draft], do: %{related_product_id: thing(world, name).id}
        save(world, :box, %{content: %{related: ids}})
      end)
      |> assert_ok()

    load = [
      :public_texts,
      :public_options,
      :price_from,
      :is_set,
      public_main_photo: [:picture],
      public_parts: [public_part_variant: [:public_product]],
      public_related: [:public_related_product]
    ]

    box =
      MishkaCommerce.public_product!(thing(world, :box).id, tenant: site_id(world), load: load)

    mug = thing(world, :mug).id

    assert [%{language: "en"}] = box.public_texts
    assert %{picture: %{relative_path: _path}} = box.public_main_photo

    assert [%{quantity: 2, public_part_variant: %{public_product: %{id: ^mug}}}] =
             box.public_parts

    assert [%{public_related_product: %{id: ^mug}}] = box.public_related
    assert %{is_set: true, price_from: 2000} = box
  end

  test "a store never sees another's product through its own rows" do
    world = shop()
    mug = thing(world, :mug)
    world = world |> store(:tea) |> draft(:bowl) |> person(:owner)

    world
    |> act("puts it in a set", fn world ->
      part = %{part_variant_id: variant(%{world | here: :kiln}, :mug).id, quantity: 1}
      save(world, :bowl, %{content: %{parts: [part]}})
    end)
    |> assert_refused("not a variant of this store")
    |> act("shows it beside", fn world ->
      save(world, :bowl, %{content: %{related: [%{related_product_id: mug.id}]}})
    end)
    |> assert_refused("not a product of this store")
    |> act("reads it", &MishkaCommerce.get_product(mug.id, as(&1)))
    |> then(&assert {:error, %{errors: [%Ash.Error.Query.NotFound{}]}} = &1.last)

    # The database's own key says no as well, whoever writes.
    assert_raise Ash.Error.Invalid, fn ->
      create!(world, MishkaCommerce.Catalogue.RelatedProduct, %{
        product_id: mug.id,
        related_product_id: mug.id
      })
    end

    assert [%{id: id}] = Ash.read!(Product, as(world))
    assert id == thing(world, :bowl).id
  end
end
