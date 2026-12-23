# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Editions do
  @moduledoc """
  The languages a product is live in, each with its own name and address: what the language switch of the site offers on its page
  and what a search engine is told. A language the seller has not finished is not there.
  """

  require Ash.Query

  alias MishkaCmsCore.Runtime.Seo
  alias MishkaCommerce.Catalogue.ProductText
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Storefront.{Address, Visitor}

  @doc "Each language of the product, `%{language:, path:, title:}`, in the order of the shop."
  @spec of(String.t(), Visitor.t()) :: [
          %{language: String.t(), path: String.t(), title: String.t()}
        ]
  def of(product_id, %{site_id: site_id} = visitor) do
    shown = ShopLanguages.shown(site_id)

    texts =
      ProductText
      |> Ash.Query.for_read(:public_read, %{}, Visitor.scope(visitor))
      |> Ash.Query.filter(product_id == ^product_id and language in ^shown)
      |> Ash.Query.select([:id, :site_id, :language, :name, :slug])
      |> Ash.read!()
      |> Map.new(&{&1.language, &1})

    for language <- shown,
        text = texts[language],
        path = Address.plain(site_id, "commerce:product", language, %{"slug" => text.slug}),
        do: %{language: language, path: path, title: text.name}
  end

  @doc "The `alternate` links of a head, one a language. None for a product in one language alone."
  @spec tags(String.t(), Visitor.t(), String.t() | nil) :: [map()]
  def tags(product_id, %{site_id: site_id} = visitor, base),
    do: product_id |> of(visitor) |> Seo.alternate_links(base, site_id)
end
