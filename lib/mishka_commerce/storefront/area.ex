# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Area do
  @moduledoc """
  What a visitor sees of the shop: its pages, search and feeds, and the admin page Storefront that keeps them.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Settings
  alias MishkaCommerce.Storefront.{Hooks, Kit, Pages, PlainFeed, Terms, Words}
  alias MishkaCommerceWeb.{FeedController, ShopPagesExportController}
  alias MishkaCommerceWeb.Live.Admin.Dashboard

  @permission ["admin:dashboard:commerce:storefront", "admin:api:commerce:storefront"]

  @impl true
  def plugins do
    [
      Hooks.Needs,
      Hooks.PageRecords,
      Hooks.PageSource,
      Hooks.PageMoved,
      Hooks.PageSeo,
      Hooks.PageFrame,
      Hooks.SitemapUrls,
      Hooks.Words,
      PlainFeed
    ]
  end

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce/storefront", Dashboard.Storefront.Index, :index},
      {:get, "/commerce/storefront/export", ShopPagesExportController, :show,
       private: %{accepts: :any}}
    ]
  end

  def routes(:api) do
    [
      {:get, "/commerce/feed/:format", FeedController, :show, private: %{accepts: :any}}
    ]
  end

  def routes(_type), do: []

  @impl true
  def menu do
    [
      %{
        key: "commerce.storefront",
        label: gettext_noop("Storefront"),
        path: "/admin/dashboard/commerce/storefront",
        module: Dashboard.Storefront.Index,
        parent: "commerce",
        order: 130,
        permissions: ["admin:dashboard:commerce:storefront"]
      }
    ]
  end

  @impl true
  def words, do: Enum.uniq(Words.all() ++ Kit.keys() ++ Pages.keys())

  @impl true
  def settings do
    [
      setting("search_in", :list,
        default: ["name", "text", "tags"],
        options: ["name", "text", "sku", "tags"],
        label: gettext_noop("The search looks at")
      ),
      setting("same_words", :text,
        default: "",
        max: 1_500,
        validate: &same_words/1,
        label: gettext_noop("Words that mean the same"),
        description: gettext_noop("One line a group: mug = cup = tumbler.")
      ),
      setting("filters", :list,
        default: ["price", "in_stock", "option"],
        label: gettext_noop("The filters of a list")
      ),
      setting("feeds_off", :list,
        default: [],
        label: gettext_noop("The feeds that are not handed out")
      ),
      setting("rich_data", :boolean,
        default: true,
        label: gettext_noop("Tell search engines the price and the stock"),
        description: gettext_noop("So a result can show the price and \"in stock\".")
      ),
      setting("sitemap", :boolean,
        default: true,
        label: gettext_noop("Put products and collections in the sitemap"),
        description: gettext_noop("A draft or an archived product is never in it.")
      ),
      setting("share_picture", :boolean,
        default: false,
        label: gettext_noop("Make a share picture for each product"),
        description: gettext_noop("The first photo with the name and the price.")
      ),
      setting("card", :select,
        default: "plain",
        options: ["plain", "framed", "edge"],
        label: gettext_noop("The card of a product")
      ),
      setting("photo", :select,
        default: "square",
        options: ["square", "tall", "wide"],
        label: gettext_noop("The shape of a photo")
      )
      | checkout()
    ]
  end

  defp checkout do
    [
      checkout("guest", true,
        label: gettext_noop("Buy without an account"),
        description: gettext_noop("The buyer can make one after the order, with one press.")
      ),
      checkout("phone", false,
        label: gettext_noop("Ask for a phone number"),
        description: gettext_noop("Couriers in some countries need it. It makes the form longer.")
      ),
      checkout("note", true,
        label: gettext_noop("Let the buyer write a note"),
        description: gettext_noop("Shown on the order and on the packing slip.")
      ),
      checkout("terms", false,
        label: gettext_noop("Tick box for the terms"),
        description: gettext_noop("With links to the terms and the returns page of the site.")
      ),
      checkout("newsletter", true,
        label: gettext_noop("Offer the newsletter"),
        description: gettext_noop("A box that is not ticked. Uses the newsletter of the CMS.")
      )
    ]
  end

  defp checkout(key, default, words) do
    Settings.define(
      "commerce.checkout." <> key,
      :boolean,
      [permission: @permission, default: default] ++ words
    )
  end

  defp setting(key, type, opts),
    do: Settings.define("commerce.storefront." <> key, type, [{:permission, @permission} | opts])

  defp same_words(text), do: match?({:ok, _lines}, Terms.same(text))
end
