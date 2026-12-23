# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.FreshStoreTest.Imprint do
  @moduledoc false
  use MishkaCommerce.Plugin.PolicyPage,
    key: "test.imprint",
    label: "Imprint",
    summary: "Who sells.",
    slug: "imprint",
    seller: true

  @impl true
  def text(%{seller: seller}), do: [%{title: "Who sells", text: seller}]
end

defmodule MishkaCommerce.Storefront.FreshStoreTest.Curious do
  @moduledoc false
  use MishkaCommerce.Plugin.PolicyPage,
    key: "test.curious",
    label: "Curious",
    summary: "Says what it is given.",
    slug: "curious"

  @impl true
  def text(store), do: [%{title: "Given", text: store |> Map.keys() |> Enum.sort() |> inspect()}]
end

defmodule MishkaCommerce.Storefront.FreshStoreTest do
  @moduledoc """
  A site the installer made a store: its pages, its blocks and its words are there, drawn by the real runtime of the CMS as a
  visitor gets them. The runtime compiles a block into a module of the whole node, so it is `async: false`.
  """

  use MishkaCommerce.Test.Case, async: false

  import MishkaCmsCore.Test.Factory
  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Storefront
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.{Languages, LiveViewHelpers, Page, Translations}
  alias MishkaCmsCore.Runtime.States.TranslationsState
  alias MishkaCommerce.{Provision, Repo}
  alias MishkaCommerce.Storefront.FreshStoreTest.{Curious, Imprint}
  alias MishkaCommerce.Storefront.{Kit, Pages, Policies, Words}
  alias MishkaCommerce.Test

  @moduletag :integration
  @keeper ["admin:dashboard:commerce:storefront"]
  @holder ["admin:dashboard:commerce:settings" | @keeper]

  defp again(world),
    do: Provision.ensure!(site_id(world), %{}, actor: Test.actor(store(world), :master))

  defp set_up(world) do
    world = furnished(world)
    :ok = Words.follow(site_id(world))
    _taken_in = :sys.get_state(TranslationsState)
    shop_pages(world)
  end

  defp draw(world, block, assigns \\ %{}) do
    language = assigns[:language] || main(world)
    :ok = Translations.put_site(site_id(world))
    Languages.speak(language)

    %{__changed__: nil, component_name: block, site: store(world).site.name, language: language}
    |> Map.merge(assigns)
    |> LiveViewHelpers.component()
    |> rendered_to_string()
  end

  defp text(html),
    do: html |> LazyHTML.from_fragment() |> LazyHTML.text() |> String.split() |> Enum.join(" ")

  defp count(html, selector),
    do: html |> LazyHTML.from_fragment() |> LazyHTML.query(selector) |> Enum.count()

  defp pages(site_id) do
    Page
    |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
    |> Ash.Query.filter(site_id == ^site_id)
    |> Ash.read!()
  end

  test "has the pages, the blocks and the words of the shop, and a second run changes nothing" do
    site = create_site!()
    master = create_user_with_permissions!(["*"])
    assert {:ok, report} = Provision.ensure!(site.id, %{}, actor: master)

    assert length(report.pages) == length(Pages.kinds())
    assert Enum.sort(report.components) == Kit.blocks() |> Enum.map(& &1.name) |> Enum.sort()
    assert Enum.all?(Pages.all(site.id), & &1.page.active)

    before = Enum.map(pages(site.id), &{&1.id, &1.updated_at})
    assert {:ok, %{pages: [], components: []}} = Provision.ensure!(site.id, %{}, actor: master)
    assert Enum.map(pages(site.id), &{&1.id, &1.updated_at}) == before
  end

  test "a page a seller moved and wrote anew is left as it is, and not written again where it was" do
    world = world() |> store(:kiln) |> furnished()
    master = Test.actor(store(world), :master)
    %{page: shop} = Enum.find(Pages.all(site_id(world)), &(&1.record == "commerce:shop"))
    mine = %{path: "/:lang/things", template: "<p>Mine</p>"}

    Page
    |> Ash.get!(shop.id, action: :master_get, actor: master)
    |> Ash.Changeset.for_update(:master_update, mine, actor: master)
    |> Ash.update!()

    assert {:ok, %{pages: []}} = again(world)

    assert [%{path: "/:lang/things", template: "<p>Mine</p>"}] =
             for(
               %{extra: %{"record" => "commerce:shop"}} = page <- pages(site_id(world)),
               do: page
             )
  end

  test "the list draws its products, its order and its way on, with no script" do
    world = world() |> store(:kiln) |> set_up()
    world = world |> live(:mug, price: 2800) |> draft(:secret)
    html = draw(world, "commerce-product-list")

    assert count(html, "[data-role=commerce-card]") == 1
    assert text(html) =~ "$28.00"
    assert text(html) =~ "1 product"
    assert count(html, "a[href^='/shop/']") == 1
    refute html =~ "phx-click"
    refute text(html) =~ words(world, :secret).name

    assert text(draw(world, "commerce-product-list", %{params: %{"q" => "teapot"}})) =~
             "Show every product"
  end

  test "a price a visitor asked for is said in a word of its own" do
    world = world() |> store(:kiln) |> set_up() |> live(:mug, price: 2800)
    html = draw(world, "commerce-filters", %{params: %{"min" => "5", "max" => "30"}})
    assert Localized.unmark(text(html)) =~ ~r/Remove From 5 .*Remove Up to 30 /
  end

  test "the page of a product says what it is, what it costs and whether it is there" do
    world = world() |> store(:kiln) |> set_up()

    world =
      live(world, :mug,
        price: 2800,
        count_stock: false,
        options: [%{name: "Size", values: ["S", "L"]}]
      )

    [%{slug: slug}] =
      Ash.load!(thing(world, :mug), :texts, tenant: site_id(world), authorize?: false).texts

    html = draw(world, "commerce-product", %{params: %{"slug" => slug}})

    assert count(html, "h1") == 1
    assert count(html, "[data-role=commerce-option]") == 2
    assert text(html) =~ "$28.00"
    assert text(html) =~ "In stock"
    assert draw(world, "commerce-product", %{params: %{"slug" => "nothing"}}) |> text() == ""
  end

  test "a cart button is put in the place left for it, on the page and on a card" do
    world = world() |> store(:kiln) |> set_up()
    world = live(world, :mug, count_stock: false)

    buy = [
      %{
        __slot__: :buy,
        inner_block: fn _changed, item -> "put #{item.buy.variant_id} #{item.buy.way}" end
      }
    ]

    wanted = "put #{variant(world, :mug).id} add"

    [%{slug: slug}] =
      Ash.load!(thing(world, :mug), :texts, tenant: site_id(world), authorize?: false).texts

    assert world |> draw("commerce-product", %{params: %{"slug" => slug}, buy: buy}) |> text() =~
             wanted

    assert world |> draw("commerce-product-list", %{buy: buy}) |> text() =~ wanted
    assert world |> draw("commerce-product-grid", %{buy: buy}) |> text() =~ wanted
  end

  test "speaks the language of the page, right to left too" do
    world = world() |> store(:tea, languages: ["en", "fa"]) |> set_up()
    translated(world, "fa", "%{count} products", "%{count} کالا")

    texts = [
      Map.put(words(world, :mug), :state, :live),
      %{language: "fa", name: unique("ماگ"), state: :live}
    ]

    world = live(world, :mug, texts: texts, price: 2800)
    html = draw(world, "commerce-product-list", %{language: "fa"})
    assert text(html) =~ "ماگ"
    refute text(html) =~ "product"
    assert count(html, "a[href^='/fa/shop/']") == 1
  end

  test "a collection has a page of its own, and a card with a photo out of it" do
    world = world() |> store(:kiln) |> set_up()
    world = world |> live(:mug) |> live(:bowl) |> draft(:secret)
    gifts = [products: [:secret, :mug, :bowl], on_home: true, note: "Small things."]
    world = world |> collection(:gifts, gifts) |> collection(:hush, hidden: true)
    %{slug: slug, name: name} = thing(world, :gifts)

    top = draw(world, "commerce-collection", %{params: %{"slug" => slug}})
    assert count(top, "h1") == 1
    assert text(top) =~ name and text(top) =~ "Small things."

    list = draw(world, "commerce-product-list", %{collection: slug})
    assert count(list, "[data-role=commerce-card]") == 2
    assert text(list) =~ "Featured"

    grid = draw(world, "commerce-product-grid", %{which: "collection", collection: slug})
    assert count(grid, "[data-role=commerce-card]") == 2

    cards = draw(world, "commerce-collection-list")
    assert count(cards, "a[href='/shop/c/#{slug}']") == 1
    assert count(cards, "img") == 1
    refute draw(world, "commerce-collection-list", %{which: "all"}) =~ thing(world, :hush).name
  end

  test "beside a product stands what shares a collection with it, unless the seller chose" do
    world = world() |> store(:kiln) |> set_up() |> live(:mug) |> live(:bowl) |> live(:jar)
    world = world |> draft(:secret) |> collection(:gifts, products: [:mug, :secret, :bowl])

    [%{slug: slug}] =
      Ash.load!(thing(world, :mug), :texts, tenant: site_id(world), authorize?: false).texts

    html = draw(world, "commerce-related-products", %{params: %{"slug" => slug}})
    assert count(html, "[data-role=commerce-card]") == 1
    assert text(html) =~ ~r/Goes well with it .*Bowl/
  end

  test "every block draws with nothing handed to it" do
    world = world() |> store(:kiln) |> set_up()
    for %{name: name} <- Kit.blocks(), do: assert(is_binary(draw(world, name)), name)
  end

  test "a page of rules is a draft until a person publishes it" do
    world = world() |> store(:kiln) |> set_up()
    master = Test.actor(store(world), :master)
    site_id = site_id(world)

    assert {:missing, nil} = Policies.state(site_id, "refunds")
    assert {:ok, page} = Policies.start(master, site_id, "refunds")
    assert {:draft, %{path: "/:lang/policies/refunds"}} = Policies.state(site_id, "refunds")
    assert {:error, :there} = Policies.start(master, site_id, "refunds")
    assert {:error, :unknown} = Policies.start(master, site_id, "nothing")

    assert {:ok, _page} = Policies.publish(master, page)
    assert {:live, _page} = Policies.state(site_id, "refunds")
  end

  test "a page of rules is in English, and says so, where the catalogue of the site has no words of the shop's language" do
    english = world() |> store(:kiln) |> set_up()
    actor = Test.actor(store(english), :master)
    assert {:ok, %{english?: false} = text} = Policies.text(actor, site_id(english), "refunds")
    assert text.title == "Refunds and returns"
    assert [%{title: "Sending something back"}, _money, %{text: broken}] = text.parts
    assert broken =~ "write to #{store(english).site.name} with a photo"

    arabic = world() |> store(:tea, languages: ["ar", "en"]) |> set_up()
    actor = Test.actor(store(arabic), :master)

    for slug <- ~w(refunds privacy terms delivery) do
      assert {:ok, %{english?: true, language: "ar"} = text} =
               Policies.text(actor, site_id(arabic), slug)

      assert text.title =~ "[ar] "
      assert Enum.all?(text.parts, &(&1.title =~ "[ar] " and &1.text =~ "[ar] "))
      refute Enum.any?(text.parts, &(&1.text =~ ~r/[{}\x{2068}]/u))
    end
  end

  test "who does not keep the storefront reads, starts and publishes no page of rules" do
    world = world() |> store(:kiln) |> set_up()
    site_id = site_id(world)
    {:ok, page} = Policies.start(Test.actor(store(world), :master), site_id, "refunds")
    clerk = Test.actor(store(world), ["admin:dashboard:commerce:order"])
    neighbour = world() |> store(:oak) |> store() |> Test.actor(@holder)

    for actor <- [clerk, neighbour, nil] do
      assert {:error, %Ash.Error.Forbidden{}} = Policies.text(actor, site_id, "terms")
      assert {:error, %Ash.Error.Forbidden{}} = Policies.start(actor, site_id, "terms")
      assert {:error, %Ash.Error.Forbidden{}} = Policies.publish_text(actor, site_id, "terms")
      assert {:error, %Ash.Error.Forbidden{}} = Policies.publish(actor, page)
    end
  end

  describe "a page of rules that says who sells" do
    setup do
      world = world() |> store(:kiln) |> set_up() |> plug_in(Imprint) |> plug_in(Curious)
      site_id = site_id(world)

      Repo.query!(
        "UPDATE mishka_commerce_store_profiles SET legal_name = $1, address = $2, phone = $3 WHERE site_id = $4",
        ["Kiln Clay BV", "Oude Kade 4, Delft", "+31 15 555 0100", Ecto.UUID.dump!(site_id)]
      )

      %{
        site_id: site_id,
        keeper: Test.actor(store(world), @keeper),
        holder: Test.actor(store(world), @holder)
      }
    end

    test "is not told to a keeper who may not open the settings, who publishes none", context do
      %{site_id: site_id, keeper: keeper, holder: holder} = context

      for slug <- ["terms", "imprint"] do
        assert {:ok, %{seller: :hidden, phone?: false} = text} =
                 Policies.text(keeper, site_id, slug, phone: true)

        refute said(text) =~ ~r/Kiln Clay|Oude Kade|555/
        assert said(text) =~ "Ask somebody who may open them"
        assert {:error, :hidden} = Policies.start(keeper, site_id, slug)
        assert {:error, :hidden} = Policies.publish_text(keeper, site_id, slug)
        assert {:missing, nil} = Policies.state(site_id, slug)

        {:ok, page} = Policies.start(holder, site_id, slug)
        assert {:error, :hidden} = Policies.publish(keeper, page)
        assert {:draft, _page} = Policies.state(site_id, slug)
      end

      assert {:ok, _page} = Policies.publish_text(keeper, site_id, "refunds")
    end

    test "names the seller for who may open the settings, and the phone only when asked",
         context do
      %{site_id: site_id, holder: holder} = context

      for slug <- ["terms", "imprint"] do
        assert {:ok, %{seller: :told, phone?: true} = text} = Policies.text(holder, site_id, slug)
        assert said(text) =~ "Kiln Clay BV\nOude Kade 4, Delft"
        refute said(text) =~ "555"
        assert {:ok, text} = Policies.text(holder, site_id, slug, phone: true)
        assert said(text) =~ "+31 15 555 0100"

        assert {:ok, %{active: true, template: template}} =
                 Policies.publish_text(holder, site_id, slug)

        assert template =~ "Kiln Clay BV"
        refute template =~ "555"
      end
    end

    test "waits for the details that are not filled in, which is not the same as hidden",
         context do
      %{site_id: site_id, keeper: keeper, holder: holder} = context

      Repo.query!("UPDATE mishka_commerce_store_profiles SET address = ' ' WHERE site_id = $1", [
        Ecto.UUID.dump!(site_id)
      ])

      assert {:ok, %{seller: :lacks} = text} = Policies.text(holder, site_id, "terms")
      refute said(text) =~ "Kiln Clay"
      assert {:error, :lacks} = Policies.publish_text(holder, site_id, "terms")
      assert {:ok, %{seller: :hidden}} = Policies.text(keeper, site_id, "terms")
    end

    test "is handed to a plugin only when it declares it", %{site_id: site_id, holder: holder} do
      assert {:ok, %{seller: :none} = text} =
               Policies.text(holder, site_id, "curious", phone: true)

      assert said(text) == "[:email, :language, :name]"
    end

    defp said(%{parts: parts}), do: Enum.map_join(parts, "\n", & &1.text)
  end
end
