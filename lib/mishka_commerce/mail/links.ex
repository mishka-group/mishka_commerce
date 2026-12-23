# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Links do
  @moduledoc """
  The addresses in an email, whole, on the domain of the store. A page of Commerce behind one is opened by a key nobody can guess
  (`MishkaCommerceWeb.MailController`), and no address says who the buyer is.
  """

  alias MishkaCmsCore.Runtime.Seo
  alias MishkaCommerce.Storefront.Address

  @doc "The order as it stands, for who has the email."
  @spec order(String.t(), String.t()) :: String.t()
  def order(key, site_id), do: whole("/commerce/emails/order/" <> key, site_id)

  @doc "Where what is owed of the order is paid."
  @spec pay(String.t(), String.t()) :: String.t()
  def pay(key, site_id), do: whole("/commerce/emails/pay/" <> key, site_id)

  @doc "What stops the emails that are not about an order, by the key of the address."
  @spec stop(String.t(), String.t(), String.t()) :: String.t()
  def stop(key, language, site_id),
    do: whole("/commerce/emails/stop/" <> key, site_id) <> in_language(language)

  @doc "What says yes to being told that a product is back, by the key of the request."
  @spec confirm(String.t(), String.t(), String.t()) :: String.t()
  def confirm(key, language, site_id),
    do: whole("/commerce/back-in-stock/confirm/" <> key, site_id) <> in_language(language)

  defp in_language(language), do: "?" <> URI.encode_query(%{"l" => language})

  @doc "The shop in `language`, or the front page of a store that shows no shop."
  @spec shop(String.t(), String.t()) :: String.t()
  def shop(language, site_id),
    do: whole(Address.plain(site_id, "commerce:shop", language, %{}) || "/", site_id)

  @doc "An address of the site as one that works outside it. One that is whole already stays."
  @spec whole(String.t() | nil, String.t()) :: String.t() | nil
  def whole(path, site_id), do: Seo.absolute(path, Address.base(site_id))
end
