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

  @impl true
  def text(%{language: "fa", name: name}),
    do: [%{title: "چه نگه می‌داریم", text: name <> " فقط سبد خرید شما را نگه می‌دارد."}]

  def text(%{name: name}),
    do: [%{title: "What we keep", text: name <> " keeps your cart, and nothing else."}]
end
