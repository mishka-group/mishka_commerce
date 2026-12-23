# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.ProductTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import Ecto.Query, only: [from: 2]
  import MishkaCommerce.Test.Catalogue, except: [live: 2, live: 3, words: 2]
  import MishkaCommerce.Test.Stock, only: [stocked: 3]
  import MishkaCommerce.Test.World, except: [store: 1, store: 2]

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Catalogue.{Product, ProductSheet}
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.{Hooks, World}
  alias MishkaCommerceWeb.Parts.Catalogue.{ProductCards, ProductWords}

  @moduletag :store
  @path "/admin/dashboard/commerce/products/"
  @keeper ["admin:dashboard:commerce:catalogue"]

  setup %{store: store} do
    %{world: %{World.world() | here: :shop, stores: %{shop: store}}}
  end

  defp selling(world, name, opts \\ []),
    do: MishkaCommerce.Test.Catalogue.live(world, name, opts)

  defp opened(site, world, name, names \\ @keeper) do
    {:ok, view, _html} = live(admin_conn(site, names), @path <> thing(world, name).id)
    ready(view)
  end

  defp ready(view) do
    at_rest(view)
    view
  end

  defp press(view, testid) do
    view |> element("[data-testid=#{testid}]") |> render_click()
    at_rest(view)
    view
  end

  defp answer(view) do
    view |> element("[data-role=gervaz-question] form") |> render_submit()
    at_rest(view)
    view
  end

  defp now(world, name),
    do: Ash.get!(Product, thing(world, name).id, tenant: site_id(world), authorize?: false)

  test "it shows the product, its variants, its shelf and what happened", %{
    site: site,
    world: world
  } do
    world = world |> selling(:mug, price: 2800) |> stocked(:mug, 7)
    view = opened(site, world, :mug)

    assert words(view, "commerce-product-status") =~ "Live"
    assert words(view, "commerce-product-variants") =~ variant(world, :mug).sku
    assert words(view, "commerce-product-variants") =~ "$28.00"
    assert has_element?(view, "[data-testid=commerce-product-variants] [style^='width: 30px']")
    assert words(view, "commerce-product-sums") =~ "1 variant, 7 to sell"
    assert words(view, "commerce-product-happened") =~ "Product made"
    assert words(view, "commerce-product-happened") =~ "Set live"
    assert has_element?(view, "[data-testid=commerce-product-edit]")

    assert has_element?(
             view,
             "a[href$='edit?at=sold_out'][data-testid=commerce-product-sold-out-change]"
           )
  end

  test "the day it was added is the store's own", %{conn: conn} do
    world = World.world() |> World.store(:tea, time_zone: "Asia/Tokyo") |> selling(:mug)
    %{id: id} = thing(world, :mug)

    MishkaCommerce.Repo.update_all(
      from(p in "mishka_commerce_products", where: p.id == type(^id, Ecto.UUID)),
      set: [inserted_at: ~U[2026-03-10 20:00:00.000000Z]]
    )

    {:ok, view, _html} = live(conn, @path <> id)
    assert view |> ready() |> render() =~ Localized.date(~D[2026-03-11])
  end

  test "a language with no text is not translated yet, and is no draft", %{
    site: site,
    world: world
  } do
    world = selling(world, :mug)
    view = opened(site, world, :mug)

    for code <- tl(MishkaCmsCore.Runtime.Languages.site(site.id)) do
      said = words(view, "commerce-product-language-#{code}")
      assert said =~ "Not translated yet"
      refute said =~ "Draft"
    end
  end

  test "its address is copied with a press", %{site: site, world: world} do
    world = selling(world, :mug)
    [%{slug: slug} | _others] = read(world, :mug, :texts)
    view = opened(site, world, :mug)
    assert has_element?(view, "[phx-hook=CopyToClipboard][data-copy$='#{slug}']")
  end

  test "one unit and many are said apart in what happened", %{site: site, world: world} do
    world = world |> selling(:mug) |> stocked(:mug, 1) |> stocked(:mug, 3)
    happened = site |> opened(world, :mug) |> words("commerce-product-happened") |> unmarked()
    assert happened =~ "1 unit "
    refute happened =~ "1 units"
    assert happened =~ "3 units "
  end

  test "a draft says so, goes live, and is taken off again after asking", %{
    site: site,
    world: world
  } do
    world = draft(world, :mug)
    view = opened(site, world, :mug)
    assert words(view, "commerce-product-banner") =~ "This product is a draft"

    press(view, "commerce-product-publish")
    assert %{status: :live} = now(world, :mug)
    assert words(view, "commerce-product-status") =~ "Live"

    press(view, "commerce-product-unpublish")
    assert %{status: :live} = now(world, :mug)
    answer(view)
    assert %{status: :draft} = now(world, :mug)
  end

  test "an archived product is brought back as a draft", %{site: site, world: world} do
    world = selling(world, :mug)
    MishkaCommerce.archive_product!(now(world, :mug), %{}, tenant: site.id, authorize?: false)
    view = opened(site, world, :mug)
    assert words(view, "commerce-product-status") =~ "Archived"

    press(view, "commerce-product-restore")
    assert %{status: :draft} = now(world, :mug)
  end

  test "a copy is made after asking, and the toast leads to it", %{site: site, world: world} do
    world = selling(world, :mug)
    view = opened(site, world, :mug)
    view |> press("commerce-product-duplicate") |> answer()
    assert has_element?(view, "[data-role=gervaz-toast] a", "Open the copy")
  end

  test "a change made elsewhere shows at once", %{site: site, world: world} do
    world = selling(world, :mug)
    view = opened(site, world, :mug)
    MishkaCommerce.hide_product!(now(world, :mug), %{}, tenant: site.id, authorize?: false)

    at_rest(view)
    assert words(view, "commerce-product-status") =~ "Hidden"
  end

  test "a cost the reader may not see is nowhere", %{site: site, world: world} do
    world =
      world
      |> selling(:mug, variants: [%{price_minor: 2800, cost_minor: 951}])
      |> stocked(:mug, 2)

    assert site |> opened(world, :mug) |> render() =~ "9.51"

    {:ok, product} = ProductSheet.read(thing(world, :mug).id, Test.actor(%{site: site}, @keeper))
    hidden = &%{&1 | cost_minor: %Ash.ForbiddenField{field: :cost_minor}}
    blind = Map.update!(product, :variants, fn variants -> Enum.map(variants, hidden) end)

    assert render_component(&ProductCards.unit/1, product: product) =~ "9.51"
    assert String.trim(render_component(&ProductCards.unit/1, product: blind)) == ""
    assert ProductWords.sums(product) =~ "at cost"
    refute ProductWords.sums(blind) =~ "at cost"
  end

  test "each place takes a plugin's part, and is empty without one", %{
    site: site,
    store: store,
    world: world
  } do
    world = selling(world, :mug)
    bare = opened(site, world, :mug)
    refute has_element?(bare, "[data-testid='commerce-part-test.product_action']")

    parts = [Hooks.ProductMain, Hooks.ProductSide, Hooks.ProductTimeline, Hooks.ProductPhone]
    for hook <- [Hooks.ProductAction | parts], do: Test.plug_in(store, hook)
    view = opened(site, world, :mug)
    id = thing(world, :mug).id

    for key <- ~w(main side timeline phone),
        do: assert(words(view, "test.product_#{key}") =~ "said of #{id}")

    view |> element("[data-testid='commerce-part-test.product_action']") |> render_click()
    assert at_rest(view) =~ "Printed #{id}"
  end

  test "a master on All stores opens and changes a product of any store", %{conn: conn} do
    other = World.world() |> World.store(:other) |> selling(:whisk)
    {:ok, view, _html} = live(conn, @path <> thing(other, :whisk).id)
    ready(view)

    view |> press("commerce-product-unpublish") |> answer()
    assert %{status: :draft} = now(other, :whisk)
  end

  test "a product of another store, or none, is not here", %{site: site} do
    other = World.world() |> World.store(:other) |> selling(:whisk)
    assert has_element?(opened(site, other, :whisk), "[data-testid=commerce-product-gone]")

    {:ok, view, _html} = live(admin_conn(site, @keeper), @path <> "nothing")
    assert has_element?(view, "[data-testid=commerce-product-gone]")
  end

  test "a person of another area never opens it", %{site: site, world: world} do
    world = selling(world, :mug)

    assert {:error, {:redirect, _elsewhere}} =
             live(
               admin_conn(site, ["admin:dashboard:commerce:order"]),
               @path <> thing(world, :mug).id
             )
  end
end
