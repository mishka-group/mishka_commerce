# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Editions do
  @moduledoc """
  The languages a product or a collection is in, each with its own name and address: what the language switch of the site offers on
  its page and what a search engine is told. A language the seller has not finished is not there. A collection has one address in
  all of them, and is in the main one and in each it has a name in.
  """

  require Ash.Query

  alias MishkaCmsCore.Runtime.{Languages, Seo}
  alias MishkaCommerce.Catalogue.{Collection, ProductText}
  alias MishkaCommerce.Catalogue.Helpers.CollectionWords
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Storefront.{Address, Visitor}

  @type t :: %{language: String.t(), path: String.t(), title: String.t()}

  @doc "Each language of the product with this id, or of the collection, in the order of the shop."
  @spec of(String.t() | Collection.t(), Visitor.t()) :: [t()]
  def of(%Collection{site_id: site_id, slug: slug} = collection, _visitor) do
    for {language, name} <- names(collection),
        path = Address.plain(site_id, "commerce:collection", language, %{"slug" => slug}),
        do: %{language: language, path: path, title: name}
  end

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

  @doc "The names of a collection as `{language, name}`, one for each language the shop shows it in."
  @spec names(Collection.t()) :: [{String.t(), String.t()}]
  def names(%Collection{site_id: site_id, name: name} = collection) do
    [main | _others] = Languages.site(site_id)

    for language <- ShopLanguages.shown(site_id),
        said = CollectionWords.name(collection, language) || if(language == main, do: name),
        do: {language, said}
  end

  @doc "The language of the edition the visitor reads: their own, else the nearest there is."
  @spec nearest([t()], Visitor.t()) :: String.t()
  def nearest(editions, %{reads: languages, main: main}) do
    there = MapSet.new(editions, & &1.language)
    Enum.find(languages, main, &(&1 in there))
  end

  @doc "The `alternate` links of a head, one a language. None for what is in one language alone."
  @spec tags([t()], Visitor.t(), String.t() | nil) :: [map()]
  def tags(editions, %{site_id: site_id}, base), do: Seo.alternate_links(editions, base, site_id)
end
