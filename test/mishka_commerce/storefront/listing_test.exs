# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.ListingTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock, only: [stocked: 3]
  import MishkaCommerce.Test.Storefront

  alias MishkaCommerce.{Events, Test}
  alias MishkaCommerce.Storefront.{SearchTerm, Tally}

  defp words(world, name, facts), do: [Map.merge(words(world, name), Map.new(facts))]
  defp told(world, name, facts), do: [texts: words(world, name, facts)]

  describe "a visitor never sees" do
    test "a draft, a product taken off, an archived one, or one of another store" do
      world =
        world()
        |> store(:other)
        |> live(:theirs)
        |> store(:plain)
        |> live(:mug)
        |> draft(:secret)
        |> live(:old)
        |> live(:gone)
        |> person(:owner)

      MishkaCommerce.archive_product!(thing(world, :old), %{}, as(world))
      MishkaCommerce.unpublish_product!(thing(world, :gone), %{}, as(world))

      for person <- [:visitor, :nobody, :owner],
          address <- ["", "q=secret", "q=old", "q=theirs", "sort=name", "stock=0", "page=2"] do
        seen = world |> person(person) |> sees(address)
        assert seen -- [:mug] == [], "#{person} at #{address} sees #{inspect(seen)}"
      end
    end

    test "anything through a parameter nobody offers" do
      world = world() |> store(:plain) |> live(:mug, tags: ["Clay"]) |> draft(:secret)

      for address <- [
            "status=draft",
            "filter[status]=draft",
            "tags=Clay",
            "sort=cost_minor",
            "sort=status",
            "option[Size][]=XL",
            "option=x",
            "min[]=1",
            "q[]=x",
            "page=-4",
            "page=zzz",
            "min=%00",
            "page=99999999999999999999999"
          ] do
        assert sees(world, address) == [:mug], address
      end
    end

    test "a language of a product that is not finished" do
      world = world() |> store(:tea, languages: ["en", "es"])
      english = Map.put(words(world, :mug), :state, :live)
      spanish = %{language: "es", name: unique("Taza"), state: :draft}
      world = live(world, :mug, texts: [english, spanish])

      assert sees(world, "", language: "en") == [:mug]
      assert sees(world, "", language: "es") == []
      assert sees(world, "q=taza", language: "es") == []
    end

    test "a product a plugin keeps back" do
      world = world() |> store(:plain) |> live(:mug) |> live(:wine)
      wine = thing(world, :wine).id

      Test.answer(store(world), Events.product_before_show(), fn %{product: %{id: id}} = asked ->
        if id == wine, do: {:refuse, "Not for everybody."}, else: {:ok, asked}
      end)

      assert sees(world, "") == [:mug]
      assert sees(world, "q=wine") == []
    end
  end

  describe "a search" do
    test "finds words of the name and of the text, their start, the name first" do
      world =
        world()
        |> store(:plain)
        |> live(:mug, told(world() |> store(:plain), :mug, name: unique("Blue mug")))

      world =
        live(
          world,
          :plate,
          told(world, :plate, name: unique("Plate"), description: "Goes with a blue mug")
        )

      assert sees(world, "q=blue+mug") == [:mug, :plate]
      assert sees(world, "q=BL+mu") == [:mug, :plate]
      assert sees(world, "q=blue+plate") == [:plate]
      assert sees(world, "q=green") == []
    end

    test "is no language of its own: nothing typed is a rule of it" do
      world = world() |> store(:plain) |> live(:mug)

      for typed <- ["'", "mug'", "!mug", "mug | plate", "\\", "mug:*", "a & b", "(((", "%", "_"] do
        assert is_list(sees(world, "q=" <> URI.encode_www_form(typed))), typed
      end

      assert sees(world, "q=" <> URI.encode_www_form("nothing | mug")) == []
    end

    test "looks at the SKU and the tags as the store chose" do
      variants = [%{price_minor: 2000, sku: "KIL-900"}]
      world = world() |> store(:plain) |> live(:mug, variants: variants, tags: ["Gift"])

      assert sees(world, "q=gift") == [:mug]
      assert sees(world, "q=kil-900") == []

      Test.put!(store(world), "commerce.storefront.search_in", ["name", "sku"])
      assert sees(world, "q=kil-900") == [:mug]
      assert sees(world, "q=gift") == []
    end

    test "finds a word by another that means the same" do
      world = world() |> store(:plain) |> live(:mug)
      assert sees(world, "q=beaker") == []

      Test.put!(store(world), "commerce.storefront.same_words", "beaker = mug\nbig plate = dish")
      assert sees(world, "q=beaker") == [:mug]
      assert sees(world, "q=big+plate") == []
    end

    test "is counted, and so is whether it found anything" do
      world = world() |> store(:plain) |> live(:mug)

      for address <- ["q=mug", "q=teapot", "q=TEAPOT", "q=ana@example.com"],
          do: listing(world, address, log: true)

      listing(world, "q=teapot&max=3", log: true)
      assert :ok = Tally.flush(site_id(world))

      counted = Ash.read!(SearchTerm, tenant: site_id(world), authorize?: false)

      assert counted |> Enum.map(&{&1.term, &1.count, &1.found}) |> Enum.sort() == [
               {"mug", 1, 1},
               {"teapot", 2, 0}
             ]

      world = person(world, :owner)
      assert [%{term: "teapot"}] = MishkaCommerce.list_found_nothing!(as(world))
    end

    test "a plugin may change its words or stop it" do
      world = world() |> store(:plain) |> live(:mug)
      question = Events.search_before_query()

      Test.answer(store(world), question, fn
        %{query: "tasse"} = asked -> {:ok, %{asked | query: "mug"}}
        %{query: "stop"} -> {:refuse, "Not here."}
        asked -> {:ok, asked}
      end)

      assert sees(world, "q=tasse") == [:mug]
      assert %{items: [], refused: "Not here."} = listing(world, "q=stop")
    end
  end

  describe "a list" do
    test "is ordered as asked" do
      world = world() |> store(:plain)

      world =
        Enum.reduce([a: 3000, b: 1000, c: 2000], world, fn {name, price}, world ->
          live(world, name, price: price)
        end)

      assert sees(world, "") == [:c, :b, :a]
      assert sees(world, "sort=price_up") == [:b, :c, :a]
      assert sees(world, "sort=price_down") == [:a, :c, :b]
      assert sees(world, "sort=name") == [:a, :b, :c]
    end

    test "is narrowed by the price, the stock and an option" do
      sizes = [%{name: "Size", values: ["S", "L"]}]

      world =
        world()
        |> store(:plain)
        |> live(:mug, price: 1000, options: sizes)
        |> live(:bowl, price: 3000)

      assert sees(world, "min=20") == [:bowl]
      assert sees(world, "max=10.00") == [:mug]
      assert sees(world, "option[Size][]=L") == [:mug]
      assert sees(world, "option[Size][]=XL") == []
      assert %{asked: %{narrowed?: true}} = listing(world, "max=10")

      Test.put!(store(world), "commerce.storefront.filters", ["price"])
      assert sees(world, "option[Size][]=XL") == [:bowl, :mug]
    end

    test "leaves out what is sold out when asked" do
      world =
        world()
        |> store(:plain)
        |> live(:mug, count_stock: true)
        |> live(:bowl, count_stock: true)

      world = stocked(world, :bowl, 3)
      assert sees(world, "stock=1") == [:bowl]
      assert sees(world, "") == [:bowl, :mug]
    end

    test "has pages, and one past the end is the last" do
      world = world() |> store(:plain)
      world = Enum.reduce([:a, :b, :c], world, &live(&2, &1))

      assert %{count: 3, pages: 2, page: 1} = listing(world, "", per_page: 2)
      assert %{page: 2, items: [_one]} = listing(world, "page=9", per_page: 2)
    end

    test "costs the same however long it is" do
      world = world() |> store(:plain)
      few = Enum.reduce([:a, :b], world, &live(&2, &1))
      {_listing, few_queries} = Test.queries(fn -> listing(few, "") end)
      many = Enum.reduce([:c, :d, :e, :f, :g], few, &live(&2, &1))
      assert {_listing, ^few_queries} = Test.queries(fn -> listing(many, "") end)
    end
  end
end
