# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.VisitorPagesTest do
  @moduledoc """
  Every page a visitor sees is a page of the site, made of blocks a seller moves in the page builder (ADR 0066). What Commerce answers at an
  address of its own is a press, a hop or a file, and stands here with its reason.
  """

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Storefront

  alias MishkaCmsCore.Runtime.PageEditions
  alias MishkaCommerce.Storefront.{Address, Hooks, Pages, Tally, VisitDay}
  alias MishkaCommerceWeb.Routes

  @draw "draw it with blocks on a page of the site (MishkaCommerce.Storefront.Pages)"
  @private ~w(commerce:order_link commerce:pay_link commerce:stop_link commerce:back_in_stock_link)
  @own ~w(commerce:cart commerce:checkout commerce:thanks)
  @endpoints %{
    {:get, "/commerce/feed/:format"} => "a file a search engine reads",
    {:post, "/webhooks/commerce/:provider/:tenant"} => "a provider tells of a payment",
    {:get, "/commerce/emails/order/:token"} => "a link of an email sent before",
    {:get, "/commerce/emails/pay/:token"} => "a link of an email sent before",
    {:post, "/commerce/emails/pay/:token"} => "the hop to the page of a provider",
    {:post, "/commerce/emails/return/:token"} => "a press",
    {:get, "/commerce/emails/stop/:token"} => "a link of an email sent before",
    {:post, "/commerce/emails/stop/:token"} => "a press, and the one click of a mail program",
    {:post, "/commerce/cart/add"} => "the press of a browser with no script",
    {:post, "/commerce/checkout/pay"} => "the hop to the page of a provider",
    {:get, "/commerce/cart/back/:key"} =>
      "a link of an email: it fills the cart and leads to its page",
    {:get, "/commerce/checkout/return"} => "the hop back from it",
    {:get, "/commerce/checkout/cancel"} => "the hop back from it, unpaid",
    {:get, "/commerce/back-in-stock/confirm/:token"} => "a link of an email sent before",
    {:post, "/commerce/back-in-stock/confirm/:token"} => "a press"
  }

  defp routes, do: Routes.routes(:public) ++ Routes.routes(:api)

  test "no page is a LiveView of ours" do
    assert for({:live, path, _live, _action} <- routes(), do: path) == [], @draw
  end

  test "each address of ours stands here with its reason" do
    ours = Enum.map(routes(), &{elem(&1, 0), elem(&1, 1)})
    assert Enum.sort(ours) == @endpoints |> Map.keys() |> Enum.sort()
  end

  test "no controller of an address a visitor opens draws HTML" do
    drawing =
      for module <- routes() |> Enum.map(&elem(&1, 2)) |> Enum.uniq(),
          File.read!(to_string(module.module_info(:compile)[:source])) =~
            ~r/text\/html|~H|\bhtml\(|\brender\(|put_view|DOCTYPE/i,
          do: module

    assert drawing == [], @draw
  end

  test "each kind of page is found by what it shows, wherever it was moved" do
    moved =
      for {%{record: record}, place} <- Enum.with_index(Pages.kinds()),
          into: %{},
          do: {record, "/:lang/moved#{place}/:slug/:token"}

    world = world() |> store(:plain) |> shop_pages(at: moved)

    for %{record: record} <- Pages.kinds() do
      captures = %{"slug" => "a", "token" => "b"}
      assert "/moved" <> _rest = Address.plain(site_id(world), record, "en", captures)
    end
  end

  test "a page behind a key is in no sitemap and no search engine, and its visits are not counted" do
    world = world() |> store(:plain) |> shop_pages()
    site = store(world).site
    pages = Map.new(Pages.definitions(site), &{&1.extra["record"], &1})

    for record <- @private do
      page = pages[record]
      assert PageEditions.robots(page.seo_tags) == :noindex
      assert String.ends_with?(page.path, "/:token")

      asked = %{record: record, site_id: site.id, params: %{"token" => "x"}, source: nil}
      assert {:reply, ^asked} = Hooks.PageSource.call(asked)
    end

    for record <- @own, do: assert(PageEditions.robots(pages[record].seo_tags) == :noindex)
    data = %{site: site, pages: Enum.map(@own ++ @private, &pages[&1]), urls: []}
    assert {:reply, %{urls: []}} = Hooks.SitemapUrls.call(data)

    assert :ok = Tally.flush(site.id)
    assert Ash.read!(VisitDay, tenant: site.id, authorize?: false) == []
  end
end
