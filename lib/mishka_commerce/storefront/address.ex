# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Address do
  @moduledoc """
  Where the shop is on a site. A page of the shop says in its `extra` what it shows, `"record" => "commerce:product"`, and that
  page's path is the only place its address is written: a seller moves `/shop/:slug` to `/things/:slug` in the page builder and
  every link, feed and search engine follows. It is found in memory, so an address costs no query.

      Address.product(visitor, "stoneware-mug")   #=> "/shop/stoneware-mug"
      Address.page(visitor, "commerce:shop")      #=> "/es/shop"

  A page that is not shown has no address, so nothing links to it. Within the shop an address carries the currency the
  visitor reads in, `?currency=EUR`, when it is not the store's own.
  """

  alias MishkaCmsCore.Runtime.{Languages, Seo}
  alias MishkaCmsCore.Runtime.States.{SiteState, WebRunTimeMetaDataState}
  alias MishkaCommerce.Storefront.Visitor

  @shop "commerce:shop"
  @product "commerce:product"
  @collection "commerce:collection"
  @own ["commerce:cart", "commerce:checkout", "commerce:thanks"]

  @doc "The kinds of page the shop has now, each with the captures its address needs."
  @spec kinds() :: [{String.t(), [String.t()]}]
  def kinds,
    do: [{@shop, []}, {@product, ["slug"]}, {@collection, ["slug"]}] ++ Enum.map(@own, &{&1, []})

  @doc "The stored path of the page of `site_id` that shows `kind` in `language`, its captures unfilled."
  @spec path(String.t(), String.t(), String.t() | nil) :: {:ok, String.t()} | :error
  def path(site_id, kind, language) do
    with {:ok, %{name: site}} <- SiteState.get(site_id),
         {:ok, path} <- WebRunTimeMetaDataState.path_for_record(site, kind, language) do
      {:ok, path}
    else
      _no_page -> :error
    end
  end

  @doc "The address of a page that shows no row, or nil when the site does not show it."
  @spec page(Visitor.t(), String.t()) :: String.t() | nil
  def page(%Visitor{} = visitor, kind), do: visitor |> fill(kind, %{}) |> in_currency(visitor)

  @doc "The address of a product by its slug in the visitor's language."
  @spec product(Visitor.t(), String.t()) :: String.t() | nil
  def product(%Visitor{} = visitor, slug),
    do: visitor |> fill(@product, %{"slug" => slug}) |> in_currency(visitor)

  @doc "The address of a collection."
  @spec collection(Visitor.t(), String.t()) :: String.t() | nil
  def collection(%Visitor{} = visitor, slug),
    do: visitor |> fill(@collection, %{"slug" => slug}) |> in_currency(visitor)

  @doc "The address of a kind in a language with no currency: the one a search engine keeps."
  @spec plain(String.t(), String.t(), String.t(), map()) :: String.t() | nil
  def plain(site_id, kind, language, captures) do
    case path(site_id, kind, language) do
      {:ok, path} -> filled(path, language, captures, site_id)
      :error -> nil
    end
  end

  @doc "A stored path filled for one language of the site."
  @spec filled(String.t(), String.t(), map(), String.t()) :: String.t() | nil
  def filled(path, language, captures, site_id),
    do: Languages.url(path, Map.put(captures, Languages.capture(), language), site_id)

  defp fill(%{site_id: site_id, language: language}, kind, captures),
    do: plain(site_id, kind, language, captures)

  @doc "What a whole address of the site starts with, nil for a site that is not loaded."
  @spec base(String.t()) :: String.t() | nil
  def base(site_id) do
    case SiteState.get(site_id) do
      {:ok, %{host: host}} -> Seo.base(host)
      _none -> nil
    end
  end

  @doc "`address` with `params` added, nested ones too."
  @spec with_params(String.t() | nil, map()) :: String.t() | nil
  def with_params(nil, _params), do: nil
  def with_params(address, params) when params == %{}, do: address
  def with_params(address, params), do: address <> "?" <> Plug.Conn.Query.encode(params)

  @doc "The parameter that carries the currency a visitor reads in; none for the store's own."
  @spec currency(Visitor.t()) :: %{String.t() => String.t()}
  def currency(%{currency: same, charged: same}), do: %{}
  def currency(%{currency: currency}), do: %{"currency" => currency}

  defp in_currency(address, visitor), do: with_params(address, currency(visitor))
end
