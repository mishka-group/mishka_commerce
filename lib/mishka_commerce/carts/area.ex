# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Area do
  @moduledoc """
  The carts area: the cart, the checkout and the way back from paying. Its pages are the shop's (`MishkaCommerce.Storefront.Pages`); here are what
  guards them, the presses of a browser with no script, and the way back from a provider.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Carts.{Hooks, News, Recovery, WonBack, Words}
  alias MishkaCommerce.Settings
  alias MishkaCommerceWeb.CartController
  alias MishkaCommerceWeb.Live.Admin.Dashboard.Cart, as: CartPage
  alias MishkaCommerceWeb.Live.Admin.Dashboard.Carts, as: CartsPage

  @impl true
  def plugins, do: [Hooks.SignedIn, Hooks.Headers, Hooks.Seo]

  @impl true
  def settings do
    [
      Settings.define(Recovery.keys().left_after, :integer,
        default: 30,
        min: 15,
        max: 180,
        unit: gettext_noop("minutes"),
        group: "buyers",
        label: gettext_noop("A cart counts as left after"),
        description: gettext_noop("So long without a press of the buyer.")
      ),
      Settings.define(Recovery.keys().first_after, :integer,
        default: 1,
        min: 1,
        max: 72,
        unit: gettext_noop("hours"),
        group: "buyers",
        label: gettext_noop("Send the first reminder of a cart after"),
        description:
          gettext_noop("The second goes a day after the cart was left, or a day after the first.")
      ),
      Settings.define(Recovery.keys().last_segment, :string, default: "")
    ]
  end

  @impl true
  def routes(:public) do
    [
      {:get, "/commerce/cart/back/:key", CartController, :return, []},
      {:post, "/commerce/cart/add", CartController, :add, []},
      {:post, "/commerce/checkout/pay", CartController, :pay, []},
      {:get, "/commerce/checkout/return", CartController, :back, []},
      {:get, "/commerce/checkout/cancel", CartController, :left, []}
    ]
  end

  def routes(:admin),
    do: [
      {:live, "/commerce/carts", CartsPage.Index, :index},
      {:live, "/commerce/carts/:id", CartPage.Index, :index}
    ]

  def routes(_type), do: []

  @impl true
  def menu do
    [
      %{
        key: "commerce.carts",
        label: gettext_noop("Abandoned carts"),
        path: "/admin/dashboard/commerce/carts",
        module: CartsPage.Index,
        parent: "commerce.orders",
        order: 24,
        permissions: ["admin:dashboard:commerce:order"]
      },
      %{
        key: "commerce.cart",
        label: gettext_noop("One cart"),
        path: "/admin/dashboard/commerce/carts/:id",
        module: CartPage.Index,
        parent: "commerce",
        nav: false,
        mark: "commerce.carts",
        permissions: ["admin:dashboard:commerce:order"]
      }
    ]
  end

  @impl true
  def listeners, do: [News, WonBack]

  @impl true
  def words, do: ["Send me news and offers by email" | Words.all()]
end
