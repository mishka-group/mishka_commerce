# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.PagesShownTest do
  @moduledoc "What a page of the shop hands its head, its frame, its blocks and the sitemap, as the CMS asks for it."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Storefront

  alias MishkaCmsCore.Runtime.{PageSource, Seo, SiteLayout}
  alias MishkaCommerce.Storefront.{Hooks, Source, Tally, VisitDay}
  alias MishkaCommerce.Test

  @shop %{path: "/:lang/shop", section: "commerce", language: nil, title: "Shop"}
  @product %{path: "/:lang/shop/:slug", section: "commerce", language: nil, title: "Product"}
  @collection %{
    path: "/:lang/shop/c/:slug",
    section: "commerce",
    language: nil,
    title: "Collection"
  }
  @paths %{
    "commerce:shop" => @shop,
    "commerce:product" => @product,
    "commerce:collection" => @collection
  }

  defp source(world, record, params, held \\ nil) do
    given =
      @paths[record]
      |> Map.put(:language, params["lang"])
      |> PageSource.given(
        site_id: site_id(world),
        current_user: person(world),
        extra: %{"record" => record},
        params: params
      )
      |> Map.put(:held, held)

    case Hooks.PageSource.call(given) do
      {:reply, :halt, %{source: source}} -> source
      {:reply, _untouched} -> nil
    end
  end

  defp head(world, record, params) do
    given =
      @paths[record]
      |> Map.merge(%{language: params["lang"], seo: %{description: nil, schema: []}})
      |> Seo.given(
        site_id: site_id(world),
        params: params,
        record: record,
        source: source(world, record, params)
      )

    {:reply, :halt, answered} = Hooks.PageSeo.call(given)
    Seo.accept(answered, given)
  end

  defp frame(world, record, params) do
    given =
      SiteLayout.given(Map.put(@paths[record], :language, params["lang"]),
        site_id: site_id(world),
        current_user: person(world),
        extra: %{"record" => record},
        params: params,
        source: source(world, record, params)
      )

    {:reply, :halt, answered} = Hooks.PageFrame.call(given)
    SiteLayout.accept(answered, given)
  end

  defp slug(world, name, language \\ "en") do
    [text] = for text <- texts(world, name), text.language == language, do: text
    text.slug
  end

  defp texts(world, name),
    do: Ash.load!(thing(world, name), :texts, tenant: site_id(world), authorize?: false).texts

  defp of(world, name), do: %{"lang" => "en", "slug" => slug(world, name)}

  test "a page of another extension is handed back untouched" do
    given = %{record: "blog:post", site_id: "x", params: %{}, source: nil}
    assert {:reply, ^given} = Hooks.PageSource.call(given)
  end

  describe "the page of a product" do
    test "is not there for a draft, an archived one, another store's or a slug nobody has" do
      world =
        world() |> store(:other) |> live(:theirs) |> store(:plain) |> draft(:secret) |> live(:old)

      theirs = slug(store(world, :other), :theirs)
      world = person(world, :owner)
      old = of(world, :old)
      assert %Source{} = source(world, "commerce:product", old)
      MishkaCommerce.archive_product!(thing(world, :old), %{}, as(world))

      for slug <- [slug(world, :secret), old["slug"], theirs, "nothing", "", nil, %{"a" => "b"}] do
        assert source(world, "commerce:product", %{"lang" => "en", "slug" => slug}) ==
                 PageSource.missing(),
               inspect(slug)
      end
    end

    test "says its price, its stock and its addresses to a search engine" do
      world =
        world() |> store(:plain) |> shop_pages() |> live(:mug, price: 2800, count_stock: false)

      params = of(world, :mug)
      head = head(world, "commerce:product", params)

      assert head.title == hd(texts(world, :mug)).name
      assert head.type == "product"
      assert String.ends_with?(head.url, "/shop/" <> params["slug"])

      assert %{"offers" => offers} = Enum.find(head.schema, &(&1["@type"] == "Product"))
      assert %{"price" => "28.00", "priceCurrency" => "USD", "availability" => there} = offers
      assert there == "https://schema.org/InStock"
      assert Enum.any?(head.schema, &(&1["@type"] == "BreadcrumbList"))
    end

    test "says its own address in another currency, and the price that is charged" do
      world =
        world() |> store(:plain) |> shop_pages() |> live(:mug, price: 1000) |> person(:owner)

      MishkaCommerce.show_currency!(%{code: "EUR", rate: "0.50"}, as(world))
      world = person(world, :visitor)
      head = head(world, "commerce:product", Map.put(of(world, :mug), "currency", "EUR"))

      refute head.url =~ "currency"
      assert %{"offers" => %{"price" => "10.00", "priceCurrency" => "USD"}} = hd(head.schema)
    end

    test "says no price to a search engine when the store turned that off" do
      world = world() |> store(:plain) |> shop_pages() |> live(:mug)
      Test.put!(store(world), "commerce.storefront.rich_data", false)
      assert head(world, "commerce:product", of(world, :mug)).schema == []
    end

    test "tells nothing of what is closed" do
      hidden = [%{price_minor: 2000, cost_minor: 777, sku: "SEEN", low_from: 3}]

      world =
        world() |> store(:plain) |> shop_pages() |> live(:mug, tags: ["Hush"], variants: hidden)

      %Source{item: item} = source(world, "commerce:product", of(world, :mug))

      for told <- [
            inspect(item, limit: :infinity),
            inspect(head(world, "commerce:product", of(world, :mug)), limit: :infinity)
          ] do
        assert told =~ "SEEN"
        refute told =~ ~r/(?<![\da-f])777(?![\da-f])/
        refute told =~ "7.77"
        refute told =~ "Hush"
      end
    end

    test "offers the languages it is finished in, each at its own address" do
      world = world() |> store(:tea, languages: ["en", "es", "fa"]) |> shop_pages()

      texts = [
        Map.put(words(world, :mug), :state, :live),
        %{language: "es", name: unique("Taza"), state: :live},
        %{language: "fa", name: unique("ماگ"), state: :draft}
      ]

      world = live(world, :mug, texts: texts)
      params = %{"lang" => "es", "slug" => slug(world, :mug, "es")}

      assert %{translations: [%{language: "en"}, %{language: "es", path: path}]} =
               frame(world, "commerce:product", params)

      assert path == "/es/shop/" <> params["slug"]

      languages =
        for %{attrs: %{"hreflang" => code}} <- head(world, "commerce:product", params).tags,
            do: code

      assert "es" in languages
      refute "fa" in languages
    end
  end

  describe "the page of a collection" do
    setup do
      names = [%{language: "es", name: "Regalos", note: "Cosas pequeñas."}]

      world =
        world()
        |> store(:tea, languages: ["en", "es", "fa"])
        |> shop_pages()
        |> live(:mug)
        |> collection(:gifts,
          products: [:mug],
          note: "Small things.",
          texts: names,
          in_menu: true
        )

      %{world: world}
    end

    test "is not there for a hidden one, a deleted one, another store's or a slug nobody has", %{
      world: world
    } do
      gifts = thing(world, :gifts)
      asked = &source(world, "commerce:collection", %{"lang" => "en", "slug" => &1})
      assert %Source{collection: %{name: name}} = asked.(gifts.slug)
      assert name == gifts.name

      hush = collection(world, :hush, hidden: true)
      far = world |> store(:other) |> collection(:far)
      world = person(world, :owner)
      MishkaCommerce.remove_collection!(gifts, %{}, as(world))

      for slug <- [
            thing(hush, :hush).slug,
            thing(far, :far).slug,
            gifts.slug,
            "no",
            "",
            nil,
            "\0"
          ],
          do: assert(asked.(slug) == PageSource.missing(), inspect(slug))
    end

    test "tells its words, its address and its languages, and never its rules", %{world: world} do
      world = collection(world, :cheap, rules: [{"price", "under", 7_777_777}], texts: [])
      gifts = thing(world, :gifts)
      params = %{"lang" => "es", "slug" => gifts.slug}
      head = head(world, "commerce:collection", params)

      assert %{title: "Regalos", description: "Cosas pequeñas."} = head
      assert String.ends_with?(head.url, "/es/shop/c/" <> gifts.slug)
      assert Enum.any?(head.schema, &(&1["@type"] == "BreadcrumbList"))

      assert for(%{attrs: %{"hreflang" => code}} <- head.tags, code != "x-default", do: code) ==
               ["en", "es"]

      assert %{translations: [%{language: "en"}, %{language: "es"}], section_bar: %{links: links}} =
               frame(world, "commerce:collection", params)

      assert [%{current: false}, %{label: "Regalos", current: true}] = links

      cheap = %{"lang" => "en", "slug" => thing(world, :cheap).slug}

      for told <- [
            head(world, "commerce:collection", cheap),
            frame(world, "commerce:collection", cheap)
          ],
          do: refute(inspect(told, limit: :infinity) =~ "7777")
    end

    test "is kept by a search engine plain, and not narrowed", %{world: world} do
      params = %{"lang" => "en", "slug" => thing(world, :gifts).slug}
      robots = &for(%{content: "noindex, follow"} = tag <- &1.tags, do: tag)
      assert world |> head("commerce:collection", params) |> robots.() == []

      assert [_told] =
               world |> head("commerce:collection", Map.put(params, "max", "3")) |> robots.()
    end
  end

  describe "the list of the shop" do
    test "is kept by a search engine plain, and neither searched nor narrowed" do
      world = world() |> store(:plain) |> shop_pages() |> live(:mug)
      assert %{tags: []} = head(world, "commerce:shop", %{"lang" => "en"})

      for more <- [%{"q" => "mug"}, %{"max" => "3"}, %{"option" => %{"Size" => ["L"]}}] do
        assert [%{attrs: %{"name" => "robots"}, content: "noindex, follow"}] =
                 head(world, "commerce:shop", Map.put(more, "lang", "en")).tags
      end
    end
  end

  test "a visit is counted once, and a change within the page is none" do
    world = world() |> store(:plain) |> live(:mug)
    first = source(world, "commerce:shop", %{"lang" => "en"})
    source(world, "commerce:shop", %{"lang" => "en", "page" => "2"}, first)
    source(world, "commerce:product", of(world, :mug))
    assert :ok = Tally.flush(site_id(world))

    counted = Ash.read!(VisitDay, tenant: site_id(world), authorize?: false)

    assert counted |> Enum.map(&{&1.kind, &1.count}) |> Enum.sort() == [
             {"product", 1},
             {"shop", 1}
           ]
  end

  describe "an old address" do
    test "leads to where the product is now, and tells nothing of one that is gone" do
      world = world() |> store(:plain) |> shop_pages() |> live(:mug) |> person(:owner)
      old = slug(world, :mug)
      [text] = texts(world, :mug)
      new = %{texts: [%{id: text.id, language: "en", name: text.name, slug: unique("new")}]}
      world = act(world, "moves the mug", &save(&1, :mug, %{content: new}))

      asked = %{
        record: "commerce:product",
        site_id: site_id(world),
        params: %{"lang" => "en", "slug" => old}
      }

      assert {:reply, {to, 301}} = Hooks.PageMoved.call(nil, asked)
      assert to == "/shop/" <> slug(world, :mug)

      MishkaCommerce.archive_product!(Ash.reload!(thing(world, :mug), as(world)), %{}, as(world))
      assert {:reply, nil} = Hooks.PageMoved.call(nil, asked)
    end
  end

  describe "a page a seller moved" do
    test "is where every link leads" do
      world =
        world()
        |> store(:plain)
        |> shop_pages(
          at: %{"commerce:product" => "/:lang/things/:slug", "commerce:shop" => "/:lang/things"}
        )
        |> live(:mug)

      assert [%{href: "/things/" <> _slug}] = listing(world, "").items
      assert head(world, "commerce:shop", %{"lang" => "en"}).url =~ "/things"
    end
  end

  describe "the sitemap" do
    test "holds each live product and each collection that is shown, and nothing else" do
      world =
        world()
        |> store(:other)
        |> live(:theirs)
        |> store(:plain)
        |> shop_pages()
        |> live(:mug)
        |> draft(:secret)
        |> collection(:gifts, products: [:mug])
        |> collection(:hush, hidden: true)

      pages =
        for {record, %{path: path}} <- @paths,
            do: %{path: path, language: nil, extra: %{"record" => record}}

      asked = %{site: store(world).site, pages: pages, urls: []}

      assert {:reply, %{urls: urls}} = Hooks.SitemapUrls.call(asked)

      assert Enum.map(urls, & &1.path) == [
               "/shop/c/" <> thing(world, :gifts).slug,
               "/shop/" <> slug(world, :mug)
             ]

      Test.put!(store(world), "commerce.storefront.sitemap", false)
      assert {:reply, ^asked} = Hooks.SitemapUrls.call(asked)
    end
  end
end
