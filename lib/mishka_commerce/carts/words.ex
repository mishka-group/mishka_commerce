# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Words do
  @moduledoc """
  What the cart and the checkout say that no template can, since it goes by a rule. The words are the site's own
  (`MishkaCommerce.Storefront.Words`), each by a name here.

  None has the name of a product or of a person in it: a sentence stands beside what it is about, so nothing has to be put in the middle of a
  text of another direction.
  """

  alias MishkaCmsCore.Runtime.Translations

  @words %{
    something: "A product",
    gone: "This is not sold any more. Take it out to go on.",
    short: "There are not that many left. Choose fewer, or take it out.",
    was: "The price changed from %{before} to %{now}.",
    in_cart: "In your cart",
    changed: "Your cart is up to date",
    taken_out: "Taken out of your cart",
    most_units: "This is the most of one thing in one order.",
    most_lines: "Your cart is full. Pay for these first, then buy the rest.",
    cart_gone: "This cart is not there any more.",
    too_fast: "That was a lot at once. Wait a moment, then try again.",
    old_page: "This page is an old one. Load it again.",
    not_there: "This is not sold right now.",
    no_cart:
      "Your browser keeps no cookies for this shop, so it cannot keep a cart. Allow them, then load the page again.",
    code_on: "The code counts",
    code_off: "The code is taken out",
    write_code: "Write a code first.",
    no_checkout: "The shop cannot take an order at this moment. Your cart is kept.",
    name: "Full name",
    company: "Company",
    line1: "Street and house number",
    line2: "Flat, floor or company (optional)",
    city: "City",
    region: "Region",
    state: "State",
    province: "Province",
    prefecture: "Prefecture",
    emirate: "Emirate",
    county: "County",
    postcode: "Postcode",
    zip: "ZIP code",
    pin: "PIN code",
    eircode: "Eircode",
    needed: "This is needed.",
    pick_country: "Choose your country.",
    check_postcode: "Check this. It is not how it is written in your country.",
    check_email: "Check your email. It looks like name@example.com.",
    check_phone: "Check your phone number.",
    accept: "Tick this to go on.",
    look: "Look at what is marked, then press once more.",
    look_lines: "Something in your cart cannot be bought now. Look at it first.",
    pick_delivery: "Choose how you get it.",
    pick_way: "Choose how you pay.",
    way_changed: "%{before} does not go with this delivery, so you now pay this way: %{now}.",
    sum_changed: "The total is another one now. Look at it, then press once more.",
    empty: "Your cart is empty.",
    not_taken: "We cannot take this order. Write to the shop if you want to know more.",
    again: "It did not work this time. Nothing was paid. Try again.",
    account_first: "Sign in to pay. This shop sells to accounts only.",
    free: "Free",
    later: "Worked out at the checkout",
    by_address: "Worked out from your address",
    items: "Products",
    discount: "Discount",
    delivery: "Delivery",
    tax: "Tax",
    tax_in: "Tax in it",
    total: "Total",
    charged: "You pay in %{currency}",
    pay: "Pay %{total}",
    order: "Place the order",
    from: "from %{price}"
  }
  @names Map.keys(@words)

  @doc "The words `name` in the language of the page, with what is put in them."
  @spec said(atom(), keyword()) :: String.t()
  def said(name, bindings \\ []) when name in @names,
    do: @words |> Map.fetch!(name) |> Translations.translate(bindings)

  @doc "How many things are in the cart, for who reads it out."
  @spec counted(non_neg_integer()) :: String.t()
  def counted(units), do: Translations.translate("%{count} things in it", count: units)

  @doc "Every key, for the page Translations."
  @spec all() :: [String.t()]
  def all, do: ["%{count} things in it" | Map.values(@words)]

  @doc "What a person typed as another system reads it: no spaces around it, plain digits and letters, and no longer than `longest`."
  @spec typed(term(), pos_integer()) :: String.t()
  def typed("" <> text, longest) do
    text
    |> String.replace_invalid("")
    |> String.normalize(:nfkc)
    |> String.replace(~r/[\x{0660}-\x{0669}\x{06F0}-\x{06F9}]/u, &digit/1)
    |> String.replace(~r/[\p{Cc}\x{2066}-\x{2069}\x{202A}-\x{202E}]+/u, " ")
    |> String.trim()
    |> String.slice(0, longest)
  end

  def typed(_no_text, _longest), do: ""

  defp digit(<<code::utf8>>) when code >= 0x06F0, do: <<code - 0x06F0 + ?0>>
  defp digit(<<code::utf8>>), do: <<code - 0x0660 + ?0>>
end
