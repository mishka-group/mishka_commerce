# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.CookiePolicy do
  @moduledoc "The page that says what the shop keeps in a browser."

  use MishkaCommerce.Plugin.PolicyPage,
    key: "my_shop.cookies",
    label: "Cookies",
    summary: "What the shop keeps in a browser.",
    slug: "cookies",
    links: ["footer"]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized

  @impl true
  def text(%{name: name}) do
    text = gettext_noop("{$store} keeps your cart, and nothing else.")
    [%{title: gettext("What we keep"), text: Localized.plain("default", text, store: name)}]
  end
end
