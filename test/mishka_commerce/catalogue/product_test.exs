# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.ProductTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.{Product, ProductText, Variant}
  alias MishkaCommerce.{EventLog, Events}

  @three [
    %{name: "Glaze", values: ["Oat", "Moss"]},
    %{name: "Size", values: ["250 ml", "350 ml", "500 ml"]},
    %{name: "Handle", values: ["Yes", "No"]}
  ]

  defp shop, do: world() |> store(:kiln) |> person(:owner)

  defp create(world, facts),
    do: MishkaCommerce.create_product(facts, as(world))

  defp named(name), do: [%{language: "en", name: name}]

  describe "options and variants" do
    test "a product with three options makes a variant of each combination, each with its SKU" do
      world =
        shop()
        |> act(
          "makes a mug",
          &create(&1, %{content: %{texts: named("Stoneware mug"), options: @three}}),
          keep: :mug
        )
        |> assert_ok()
        |> assert_told(Events.product_created())
        |> assert_announced("products", :created)

      variants = variants(world, :mug)
      assert length(variants) == 12
      assert variants |> MapSet.new(& &1.option_values) |> MapSet.size() == 12

      assert %{sku: "KC-STO-OAT-250-YES", option_values: values} = hd(variants)
      assert values == %{"Glaze" => "Oat", "Size" => "250 ml", "Handle" => "Yes"}
      assert %{status: :draft, version: 1} = thing(world, :mug)
    end

    test "a product with no option has one variant" do
      world =
        act(shop(), "makes a bowl", &create(&1, %{content: %{texts: named("Bowl")}}), keep: :bowl)

      assert [%{sku: "KC-BOW", option_values: values}] = variants(world, :bowl)
      assert values == %{}
    end

    test "the limits are said and kept" do
      sizes = Enum.map(1..5, &"#{&1} l")
      too_many = [%{name: "A", values: sizes}, %{name: "B", values: sizes}]
      four = Enum.map(1..4, &%{name: "Option #{&1}", values: ["x"]})

      shop()
      |> act("25 variants", &create(&1, %{content: %{texts: named("Big"), options: too_many}}))
      |> assert_refused("make 25 variants, and a product has 24 at most")
      |> act("4 options", &create(&1, %{content: %{texts: named("Big"), options: four}}))
      |> assert_refused("at most")
      |> assert_unchanged(fn world ->
        photos = for _nine <- 1..9, do: %{media_id: Ash.UUID.generate()}
        act(world, "9 photos", &create(&1, %{content: %{texts: named("Big"), photos: photos}}))
      end)
      |> assert_refused("at most")
    end

    test "an option is named once and has values that are told apart" do
      for {options, sentence} <- [
            {[%{name: "Size", values: ["S"]}, %{name: "size", values: ["L"]}], "twice"},
            {[%{name: " ", values: ["S"]}], "needed"},
            {[%{name: "Size", values: []}], "at least one"},
            {[%{name: "Size", values: ["S", "s"]}], "twice"},
            {[%{name: "Size", values: ["S/M"]}], "slash"}
          ] do
        shop()
        |> act("options", &create(&1, %{content: %{texts: named("Mug"), options: options}}))
        |> assert_refused(sentence)
      end
    end

    test "only the combinations that are named are sold, and each must be one" do
      options = [%{name: "Size", values: ["250 g", "1 kg"]}, %{name: "Grind", values: ["Bean"]}]
      one = %{option_values: %{"size" => "250 G", "Grind" => "Bean"}, price: 900}

      world =
        shop()
        |> draft(:coffee, options: options, variants: [one])

      assert [%{option_values: %{"Size" => "250 g", "Grind" => "Bean"}}] =
               variants(world, :coffee)

      world
      |> act("a value there is not", fn world ->
        save(world, :coffee, %{
          content: %{variants: [%{option_values: %{"Size" => "2 kg", "Grind" => "Bean"}}]}
        })
      end)
      |> assert_refused("value its option does not have")
      |> act("a value left out", fn world ->
        save(world, :coffee, %{content: %{variants: [%{option_values: %{"Size" => "1 kg"}}]}})
      end)
      |> assert_refused("each option")
      |> act("no variant", &save(&1, :coffee, %{content: %{variants: []}}))
      |> assert_refused("at least one")
    end

    test "a new value adds its variants with the first one's price and keeps the others as they are" do
      world = draft(shop(), :mug, options: [%{name: "Size", values: ["S", "L"]}], price: 2800)
      before = Map.new(variants(world, :mug), &{&1.option_values, &1.id})
      [size] = read(world, :mug, :options)

      world =
        act(world, "adds a size", fn world ->
          save(world, :mug, %{
            content: %{options: [%{id: size.id, name: "Volume", values: ["S", "M", "L"]}]}
          })
        end)
        |> assert_ok()

      variants = variants(world, :mug)
      assert Enum.map(variants, & &1.option_values["Volume"]) == ["S", "M", "L"]
      assert Enum.map(variants, &Amount.plain(&1.price)) == ["28.00", "28.00", "28.00"]

      assert Enum.map(variants, & &1.id) -- Map.values(before) == [Enum.at(variants, 1).id]
    end

    test "a variant is not taken off while something holds it, nor its product deleted" do
      held = fn _ids, _site_id -> {:refuse, "is in an open order"} end
      size = %{name: "Size", values: ["S", "L"]}
      world = draft(shop(), :mug, options: [size])

      world
      |> assert_unchanged(fn world ->
        act(world, "drops a size", fn world ->
          MishkaCommerce.update_product(
            thing(world, :mug),
            %{content: %{options: [%{size | values: ["S"]}]}},
            [context: %{holders: [held]}] ++ as(world)
          )
        end)
        |> assert_refused("open order")
        |> act("deletes it", fn world ->
          MishkaCommerce.delete_product(
            thing(world, :mug),
            [context: %{holders: [held]}] ++ as(world)
          )
        end)
        |> assert_refused("open order")
      end)
      |> act("deletes it", &MishkaCommerce.delete_product(thing(&1, :mug), as(&1)))
      |> assert_ok()
      |> assert_told(Events.product_deleted())
      |> assert_announced("products", :deleted)
    end
  end

  describe "SKUs" do
    test "a SKU is one a store, whatever its case, and free in another store" do
      world = draft(shop(), :mug, variants: [%{sku: "KC-1", price: 100}])
      again = %{content: %{texts: named("Bowl"), variants: [%{sku: "kc-1"}]}}

      world
      |> act("the same SKU", &create(&1, again))
      |> assert_refused("another variant of this store has this SKU")
      |> store(:matcha)
      |> person(:owner)
      |> act("in another store", fn world ->
        create(world, put_in(again.content.texts, [%{language: "ja", name: "茶碗"}]))
      end)
      |> assert_ok()
    end

    test "the database keeps it when two are saved at once" do
      world = shop() |> draft(:mug) |> draft(:bowl)
      sku = variant(world, :mug).sku

      assert {:error, error} =
               world
               |> variant(:bowl)
               |> Ash.Changeset.for_update(:update, %{sku: String.downcase(sku)},
                 tenant: site_id(world),
                 authorize?: false
               )
               |> Ash.update()

      assert Exception.message(error) =~ "another variant of this store has this SKU"
    end

    test "one that is made gets a number until it is free, and NEW for a name with no Latin letter" do
      world =
        world()
        |> store(:matcha)
        |> person(:owner)
        |> act("a", &create(&1, %{content: %{texts: [%{language: "ja", name: "茶碗"}]}}), keep: :a)
        |> act("b", &create(&1, %{content: %{texts: [%{language: "ja", name: "茶筅"}]}}), keep: :b)

      assert [variant(world, :a).sku, variant(world, :b).sku] == ["MD-NEW", "MD-NEW-2"]
    end
  end

  describe "texts" do
    test "there is one state a language, and the main one goes with the product" do
      world = draft(shop(), :mug)
      states = fn world -> read(world, :mug, :language_states) end
      assert states.(world) == %{"en" => :draft, "es" => :not_translated}

      world =
        world
        |> act("translates", fn world ->
          [%{name: name}] = read(world, :mug, :texts)
          texts = named(name) ++ [%{language: "es", name: "Taza"}]
          save(world, :mug, %{content: %{texts: texts}})
        end)
        |> assert_ok()
        |> refresh(:mug)

      assert states.(world) == %{"en" => :draft, "es" => :draft}

      world =
        world
        |> act("publishes", &MishkaCommerce.publish_product(thing(&1, :mug), as(&1)), keep: :mug)
        |> act("shows Spanish", fn world ->
          MishkaCommerce.set_product_language(thing(world, :mug), "es", :live, as(world))
        end)
        |> assert_ok()
        |> refresh(:mug)

      assert states.(world) == %{"en" => :live, "es" => :live}

      world
      |> act("hides English", fn world ->
        MishkaCommerce.set_product_language(thing(world, :mug), "en", :draft, as(world))
      end)
      |> assert_refused("main one")
    end

    test "a name is needed in the main language, and in another before it goes live" do
      shop()
      |> act("no words", &create(&1, %{}))
      |> assert_refused("main language")
      |> act("Spanish alone", fn world ->
        create(world, %{content: %{texts: [%{language: "es", name: "Taza"}]}})
      end)
      |> assert_refused("main language")
      |> act("a nameless language live", fn world ->
        texts = named("Mug") ++ [%{language: "es", tagline: "Hecha a mano", state: :live}]
        create(world, %{content: %{texts: texts}})
      end)
      |> assert_refused("before this language goes live")
      |> act("a language the site has not", fn world ->
        create(world, %{content: %{texts: named("Mug") ++ [%{language: "fr", name: "Tasse"}]}})
      end)
      |> assert_refused("not a language of this site")
      |> act("a long name", &create(&1, %{content: %{texts: named(String.duplicate("a", 121))}}))
      |> assert_refused("name")
    end

    test "an address is one a store and language: a made one gets a number, a typed one is refused" do
      make = &create(&1, %{content: %{texts: named("Tea Bowl")}})
      world = shop() |> act("one", make, keep: :one) |> act("two", make, keep: :two)

      slug = fn world, name -> hd(read(world, name, :texts)).slug end
      assert [slug.(world, :one), slug.(world, :two)] == ["tea-bowl", "tea-bowl-2"]

      world
      |> act("types a taken one", fn world ->
        save(world, :two, %{content: %{texts: [%{language: "en", slug: "Tea bowl"}]}})
      end)
      |> assert_refused("another product has this address")
      |> store(:tea)
      |> person(:owner)
      |> act("in another store", make, keep: :theirs)
      |> then(&assert slug.(&1, :theirs) == "tea-bowl")
    end

    test "an address that was live is kept, and leads to the new one" do
      world = live(shop(), :mug)
      [%{slug: before}] = read(world, :mug, :texts)

      world =
        act(world, "a new address", fn world ->
          save(world, :mug, %{content: %{texts: [%{language: "en", slug: "the-mug"}]}})
        end)

      visitor = [tenant: site_id(world)]
      assert {:ok, nil} = MishkaCommerce.public_product_text("en", before, not_found(visitor))

      assert {:ok, %ProductText{slug: "the-mug"} = text} =
               MishkaCommerce.former_product_text("en", before, visitor)

      assert text.product_id == thing(world, :mug).id
    end
  end

  defp not_found(opts), do: [{:not_found_error?, false} | opts]

  describe "photos and products beside it" do
    test "a photo is a picture of the store's own library, and may show a variant" do
      world =
        shop() |> store(:tea) |> thing(:theirs, &picture/1) |> store(:kiln) |> person(:owner)

      world = draft(world, :mug, options: [%{name: "Size", values: ["S", "L"]}])
      photo = %{media_id: picture(world), alt: "The large one", variant: %{"Size" => "L"}}

      world =
        world
        |> act("adds one", &save(&1, :mug, %{content: %{photos: [photo]}}))
        |> assert_ok()

      assert [%{variant_id: id, position: 0}] = read(world, :mug, :photos)
      assert id == variant(world, :mug, %{"Size" => "L"}).id

      assert [%{picture: %{relative_path: "" <> _path}}] =
               Ash.load!(read(world, :mug, :photos), :picture,
                 tenant: site_id(world),
                 authorize?: false
               )

      world
      |> refresh(:mug)
      |> act("another store's picture", fn world ->
        save(world, :mug, %{content: %{photos: [%{media_id: thing(world, :theirs)}]}})
      end)
      |> assert_refused("not a picture of this site")
    end

    test "products beside it are the store's own, in the order given, and counted ones stay" do
      world = shop() |> draft(:mug) |> draft(:bowl) |> draft(:vase) |> draft(:cup)
      ids = &Enum.map(&1, fn name -> %{related_product_id: thing(world, name).id} end)

      create!(
        world,
        MishkaCommerce.Catalogue.RelatedProduct,
        %{product_id: thing(world, :mug).id, related_product_id: thing(world, :cup).id},
        action: :system_bought_together
      )

      world =
        world
        |> act(
          "chooses two",
          &save(&1, :mug, %{related_way: :hand, content: %{related: ids.([:vase, :bowl])}})
        )
        |> assert_ok()
        |> refresh(:mug)

      by_hand =
        for %{source: :hand} = row <- read(world, :mug, :related), do: row.related_product_id

      assert by_hand == [thing(world, :vase).id, thing(world, :bowl).id]
      assert length(read(world, :mug, :related)) == 3

      world
      |> act("itself", &save(&1, :mug, %{content: %{related: ids.([:mug])}}))
      |> assert_refused("the product itself")
      |> act("one there is not", fn world ->
        save(world, :mug, %{content: %{related: [%{related_product_id: Ash.UUID.generate()}]}})
      end)
      |> assert_refused("not a product of this store")
    end
  end

  describe "a save" do
    test "writes everything or nothing, and says which row is wrong" do
      world = draft(shop(), :mug, options: [%{name: "Size", values: ["S", "L"]}])
      [small, large] = variants(world, :mug)

      wrong = [
        %{id: small.id, price: 5000},
        %{id: large.id, price: 900, compare_at: 800}
      ]

      world
      |> assert_unchanged(fn world ->
        act(world, "a wrong row", &save(&1, :mug, %{type: "Cups", content: %{variants: wrong}}))
      end)
      |> assert_refused("higher than the price")
      |> then(fn %{last: {:error, %{errors: [error]}}} ->
        assert [:content, :variants, 1] = error.path
        assert error.field == :compare_at
      end)
    end

    test "of somebody who saw an older product is refused, a price changed in a list too" do
      world = live(shop(), :mug)
      seen = thing(world, :mug)

      world
      |> act("a colleague changes the price", fn world ->
        MishkaCommerce.reprice_variant(
          variant(world, :mug),
          %{price: money_of(world, 3100)},
          as(world)
        )
      end)
      |> assert_ok()
      |> assert_told(Events.product_updated())
      |> assert_announced("products", :changed)
      |> act("saves what they saw", fn world ->
        MishkaCommerce.update_product(seen, %{type: "Cups"}, as(world))
      end)
      |> then(&assert {:error, %{errors: [%Ash.Error.Changes.StaleRecord{}]}} = &1.last)
      |> then(fn _stale -> world end)
      |> refresh(:mug)
      |> act("reads and saves again", &save(&1, :mug, %{type: "Cups"}))
      |> assert_ok()
    end

    test "is written down once for the product and for each variant it changed" do
      world = draft(shop(), :mug, options: [%{name: "Size", values: ["S", "L"]}])
      [small, large] = variants(world, :mug)
      rows = [%{id: small.id, price: 5000}, %{id: large.id}]

      act(world, "a price", &save(&1, :mug, %{content: %{variants: rows}}))
      logged = Ash.read!(EventLog, authorize?: false, page: false)

      mine =
        for %{site_id: id, action: :update} = event <- logged, id == site_id(world), do: event

      assert Enum.count(mine, &(&1.resource == Variant and &1.record_id == small.id)) == 2
      assert Enum.count(mine, &(&1.resource == Variant and &1.record_id == large.id)) == 1
      assert Enum.any?(mine, &(&1.resource == Product and &1.actor_id == person(world).id))
    end

    test "sold ahead needs a day, from the store's own today on" do
      world = draft(shop(), :mug)
      yesterday = Date.add(Date.utc_today(), -2)

      world
      |> act("no day", &save(&1, :mug, %{sold_out_way: :pre_order}))
      |> assert_refused("sold ahead")
      |> act(
        "a day gone",
        &save(&1, :mug, %{sold_out_way: :pre_order, pre_order_ship_by: yesterday})
      )
      |> assert_refused("today or later")
      |> act("next week", fn world ->
        save(world, :mug, %{
          sold_out_way: :pre_order,
          pre_order_ship_by: Date.add(Date.utc_today(), 7),
          pre_order_cap: 40
        })
      end)
      |> assert_ok()
    end
  end

  test "a copy is a draft with all its parts, its own SKUs and address, and no barcode" do
    world =
      live(shop(), :mug,
        type: "Drinkware",
        options: [%{name: "Size", values: ["S"]}],
        variants: [
          %{
            option_values: %{"Size" => "S"},
            sku: "MUG-S",
            price: 900,
            barcode: "4006381333931"
          }
        ]
      )

    copy = &MishkaCommerce.duplicate_product(thing(&1, :mug).id, as(&1))

    world =
      world
      |> act("copies it", copy, keep: :copy)
      |> assert_ok()
      |> act("copies it again", copy, keep: :again)

    assert %{status: :draft, type: "Drinkware"} = thing(world, :copy)
    assert %{sku: "MUG-S-COPY", price: price, barcode: nil} = variant(world, :copy)
    assert price == Amount.of("USD", 9)
    assert variant(world, :again).sku == "MUG-S-COPY-2"
    assert [%{name: name, slug: slug}] = read(world, :copy, :texts)
    assert name =~ "(copy)"
    refute slug == hd(read(world, :mug, :texts)).slug
    assert length(read(world, :copy, :photos)) == 1

    world
    |> store(:tea)
    |> person(:owner)
    |> act("another store copies it", copy)
    |> assert_refused("could not be found")
  end

  test "who holds the catalogue writes it, and nobody else" do
    world = draft(shop(), :mug)

    for who <- [:packer, :nobody, :visitor] do
      world
      |> person(who)
      |> act("saves", &save(&1, :mug, %{type: "Cups"}))
      |> assert_forbidden()
    end

    world
    |> person(:clerk, ["admin:dashboard:commerce:catalogue"])
    |> act("saves", &save(&1, :mug, %{type: "Cups"}))
    |> assert_ok()
    |> person(:master)
    |> act("saves in any store", fn world ->
      product =
        Ash.get!(Product, thing(world, :mug).id, action: :master_get, actor: person(world))

      product
      |> Ash.Changeset.for_update(
        :master_update,
        %{type: "Bowls", content: %{texts: [%{language: "en", name: "Bowl"}]}},
        actor: person(world)
      )
      |> Ash.update()
    end)
    |> assert_ok()
    |> person(:owner)
    |> act("writes a variant past its product", fn world ->
      Ash.update(variant(world, :mug), %{price: money_of(world, 1)}, as(world))
    end)
    |> assert_forbidden()
  end
end
