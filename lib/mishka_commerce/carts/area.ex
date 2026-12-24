# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Area do
  @moduledoc """
  The carts area: the cart, the checkout and the way back from paying. Its pages are the shop's (`MishkaCommerce.Storefront.Pages`); here are what
  guards them, the presses of a browser with no script, and the way back from a provider.
  """

  @behaviour MishkaCommerce.Area

  alias MishkaCommerce.Carts.{Hooks, News, Words}
  alias MishkaCommerceWeb.CartController

  @impl true
  def plugins, do: [Hooks.SignedIn, Hooks.Headers, Hooks.Seo]

  @impl true
  def routes(:public) do
    [
      {:post, "/commerce/cart/add", CartController, :add, []},
      {:post, "/commerce/checkout/pay", CartController, :pay, []},
      {:get, "/commerce/checkout/return", CartController, :back, []},
      {:get, "/commerce/checkout/cancel", CartController, :left, []}
    ]
  end

  def routes(_type), do: []

  @impl true
  def listeners, do: [News]

  @impl true
  def words, do: ["Send me news and offers by email" | Words.all()]
end
