# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Links do
  @moduledoc """
  The addresses in an email, whole, on the domain of the store. What is behind one is a page of the site
  (`MishkaCommerce.Mail.LinkPages`), wherever a seller moved it, opened by a key nobody can guess, and no address says who the buyer is.

  Where the site does not show that page, the address is the one of `MishkaCommerceWeb.MailController`, which leads to the shop until it is back.
  """

  alias MishkaCmsCore.Runtime.Seo
  alias MishkaCommerce.Mail.LinkPages
  alias MishkaCommerce.Storefront.Address

  @presses %{
    order: "/commerce/emails/order/",
    pay: "/commerce/emails/pay/",
    return: "/commerce/emails/return/",
    stop: "/commerce/emails/stop/",
    confirm: "/commerce/back-in-stock/confirm/"
  }

  @doc "The order as it stands, for who has the email."
  @spec order(String.t(), String.t(), String.t()) :: String.t()
  def order(key, language, site_id), do: page(:order, key, language, site_id)

  @doc "Where what is owed of the order is paid."
  @spec pay(String.t(), String.t(), String.t()) :: String.t()
  def pay(key, language, site_id), do: page(:pay, key, language, site_id)

  @doc """
  What stops the emails that are not about an order, by the key of the address: `href` is the page that asks, for a person, and `at_once`
  what a mail program sends its one click to.
  """
  @spec stop(String.t(), String.t(), String.t()) :: %{href: String.t(), at_once: String.t()}
  def stop(key, language, site_id) do
    %{
      href: page(:stop, key, language, site_id),
      at_once: :stop |> press(key, language) |> whole(site_id)
    }
  end

  @doc "What brings a left cart back, by the key of a reminder or of the cart."
  @spec cart(String.t(), String.t() | nil, String.t()) :: String.t()
  def cart(key, language, site_id) do
    asked = if language, do: "?" <> URI.encode_query(%{"l" => language}), else: ""
    whole("/commerce/cart/back/" <> URI.encode(key, &URI.char_unreserved?/1) <> asked, site_id)
  end

  @doc "What says yes to being told that a product is back, by the key of the request."
  @spec confirm(String.t(), String.t(), String.t()) :: String.t()
  def confirm(key, language, site_id), do: page(:confirm, key, language, site_id)

  @doc "Where a press on the page of `kind` goes, on the site itself; `:return` is that of what is sent back, on the page of the order."
  @spec press(LinkPages.kind() | :return, String.t(), String.t()) :: String.t()
  def press(kind, key, language),
    do:
      @presses[kind] <>
        URI.encode(key, &URI.char_unreserved?/1) <> "?" <> URI.encode_query(%{"l" => language})

  defp page(kind, key, language, site_id) do
    address = LinkPages.address(kind, key, language, site_id) || press(kind, key, language)
    whole(address, site_id)
  end

  @doc "The shop in `language`, or the front page of a store that shows no shop."
  @spec shop(String.t(), String.t()) :: String.t()
  def shop(language, site_id),
    do: whole(Address.plain(site_id, "commerce:shop", language, %{}) || "/", site_id)

  @doc "An address of the site as one that works outside it. One that is whole already stays."
  @spec whole(String.t() | nil, String.t()) :: String.t() | nil
  def whole(path, site_id), do: Seo.absolute(path, Address.base(site_id))
end
