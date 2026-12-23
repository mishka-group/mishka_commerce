# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.PriceListTest do
  use MishkaCommerce.Test.FeedCase, plugin: MyShop.PriceList, async: true

  import MishkaCommerce.Test.{Catalogue, Storefront, World}

  alias MishkaCommerce.Storefront.Feeds

  test "a product with no barcode is counted as left out" do
    world =
      world()
      |> store(:kiln)
      |> plug_in(MyShop.PriceList)
      |> shop_pages()
      |> live(:mug, variants: [%{price_minor: 2800, barcode: "4006381333931"}])
      |> live(:bowl)

    [{_plugin, feed}] = for {MyShop.PriceList, _feed} = one <- Feeds.all(site_id(world)), do: one

    MishkaCommerce.build_feed_now!(feed, tenant: site_id(world), authorize?: false)
    assert %{failure: 0} = AshOban.Test.schedule_and_run_triggers({feed.__struct__, :build})

    assert {:ok, %{body: body}} = Feeds.file(site_id(world), "my_shop.price_list")
    assert Enum.join(body) == "barcode,price USD\n\"4006381333931\",28.00\n"

    assert %{count: 1, left_out: %{"no_barcode" => 1}} =
             Ash.reload!(feed, tenant: site_id(world), authorize?: false)
  end
end

defmodule MyShop.FastSearchTest do
  use MishkaCommerce.Test.SearchSourceCase, plugin: MyShop.FastSearch, async: true

  import MishkaCommerce.Test.{Catalogue, Storefront, World}

  test "a buyer finds what it answers, and never a draft it answered" do
    world =
      world()
      |> store(:kiln)
      |> plug_in(MyShop.FastSearch)
      |> live(:mug, type: "Gift")
      |> live(:bowl)
      |> draft(:secret, type: "Gift")

    assert sees(world, "q=present") == [:mug]
    assert sees(world, "q=bowl") == [:bowl]
  end
end

defmodule MyShop.AnalyticsTest do
  use MishkaCommerce.Test.TagCase, plugin: MyShop.Analytics, async: true

  alias MishkaCommerce.Storefront.Tags

  test "it loads for who agreed to be counted, and for nobody else", %{store: store, other: other} do
    page = %{kind: "commerce:product", id: nil}

    assert [%{src: "https://stats.example.com/tag.js"}] =
             Tags.allowed(store.site.id, page, ["analytics"])

    assert [] = Tags.allowed(store.site.id, page, ["marketing"])
    assert [] = Tags.allowed(store.site.id, page, nil)
    assert [] = Tags.allowed(other.site.id, page, ["analytics"])
  end
end

defmodule MyShop.CookiePolicyTest do
  use MishkaCommerce.Test.PolicyPageCase, plugin: MyShop.CookiePolicy, async: true

  alias MishkaCommerce.Storefront.Policies

  test "the store that has it is offered the page", %{store: store, other: other} do
    assert "cookies" in slugs(store)
    refute "cookies" in slugs(other)
  end

  defp slugs(%{site: site}), do: Enum.map(Policies.kinds(site.id), & &1.slug)
end

defmodule MyShop.SizeGuideTest do
  use MishkaCommerce.Test.BlockCase, plugin: MyShop.SizeGuide, async: false
end
