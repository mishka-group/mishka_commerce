# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Hooks.SitemapUrls do
  @moduledoc """
  Adds the products and the collections of the shop to the site's `/sitemap.xml`, on `seo:sitemap:urls`: each live product and
  each collection that is not hidden, in each language it is in, read as a guest a hundred at a time while the file is built. A
  store that turned `commerce.storefront.sitemap` off adds none, and one whose page of either is not shown adds none of those.
  """

  use MishkaInstaller.Event.Hook, event: "seo:sitemap:urls", initial: %{priority: 60}

  require Ash.Query

  alias MishkaCmsCore.Runtime.Compilers.SitemapCompiler
  alias MishkaCmsCore.Runtime.{PageEditions, Seo}
  alias MishkaCommerce.Catalogue.{Collection, Product, ProductText}
  alias MishkaCommerce.Settings
  alias MishkaCommerce.Storefront.{Address, Editions, Shown}

  @at_a_time 100

  @impl true
  def call(%{site: %{id: site_id}, pages: pages, urls: urls} = data)
      when is_binary(site_id) and is_list(pages) do
    more =
      if Settings.get("commerce.storefront.sitemap", site_id), do: ours(pages, site_id), else: []

    {:reply, if(more == [], do: data, else: %{data | urls: Stream.concat([urls | more])})}
  end

  def call(data), do: {:reply, data}

  defp ours(pages, site_id) do
    for {record, rows} <- [
          {"commerce:collection", &collections/2},
          {"commerce:product", &products/2}
        ],
        page = Enum.find(pages, &(Seo.record_of(&1.extra) == record)),
        do: rows.(page, site_id)
  end

  defp collections(page, site_id) do
    languages = PageEditions.served_languages(page, site_id)

    Collection
    |> Ash.Query.for_read(:public_read, %{}, tenant: site_id)
    |> SitemapCompiler.stream_rows(actor: nil, tenant: site_id)
    |> Stream.flat_map(fn %{slug: slug, updated_at: updated_at} = collection ->
      for {language, _name} <- Editions.names(collection),
          language in languages,
          do: %{language: language, slug: slug, updated_at: updated_at}
    end)
    |> Stream.map(&entry(page.path, &1, site_id))
    |> Stream.reject(&is_nil(&1.path))
  end

  defp products(page, site_id) do
    languages = PageEditions.served_languages(page, site_id)

    ProductText
    |> Ash.Query.for_read(:public_read, %{}, tenant: site_id)
    |> Ash.Query.filter(language in ^languages)
    |> Ash.Query.select([:id, :site_id, :product_id, :slug, :language, :updated_at])
    |> SitemapCompiler.stream_rows(actor: nil, tenant: site_id)
    |> Stream.chunk_every(@at_a_time)
    |> Stream.flat_map(&shown(&1, site_id))
    |> Stream.map(&entry(page.path, &1, site_id))
    |> Stream.reject(&is_nil(&1.path))
  end

  defp shown(texts, site_id) do
    ids = texts |> Enum.map(& &1.product_id) |> Enum.uniq()

    shown =
      Product
      |> Ash.Query.for_read(:public_read, %{}, tenant: site_id)
      |> Ash.Query.filter(id in ^ids)
      |> Ash.read!()
      |> Shown.keep(site_id, nil)
      |> MapSet.new(& &1.id)

    Enum.filter(texts, &(&1.product_id in shown))
  end

  defp entry(path, text, site_id) do
    %{
      path: Address.filled(path, text.language, %{"slug" => text.slug}, site_id),
      lastmod: text.updated_at,
      images: []
    }
  end
end
