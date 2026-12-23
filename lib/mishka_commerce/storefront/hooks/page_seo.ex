# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Hooks.PageSeo do
  @moduledoc """
  The head of a page of the shop, on `runtime:page:seo`: the words, the photo, the one address and the languages of a product
  or a collection, and what a search engine reads of the price (`MishkaCommerce.Storefront.RichData`).

  It says what the page read as its visitor (`MishkaCommerce.Storefront.Source`), and for an editor's preview, which has no
  visitor, what a guest would. What the page sets itself wins, and may name `{{product.name}}`, `{{product.price}}` and
  the others of `var_docs`.

  The address is always the plain one: a product read in another currency or with a variant chosen is the same product, and a
  search or a narrowed list, of which there is no end, asks not to be kept (`noindex, follow`). The words the page was made with are
  said in its language, and what a seller wrote as it is.

  A product or a collection with no words in the language of the page is shown in another it has. The one address is then that of the
  words, so a search engine keeps the page they belong to, and only the languages it truly has are named.

  A store turns the rich data and the drawn share picture on and off (`commerce.storefront.rich_data`,
  `commerce.storefront.share_picture`); without the picture a link shows the photo of the product.
  """

  use Gettext, backend: MishkaCmsCore.Gettext
  use MishkaInstaller.Event.Hook, event: "runtime:page:seo", initial: %{priority: 60}

  alias MishkaCmsCore.Runtime.Seo
  alias MishkaCommerce.Settings

  alias MishkaCommerce.Storefront.{
    Address,
    Editions,
    Groups,
    Listing,
    Pages,
    RichData,
    Source,
    Words
  }

  @impl true
  def call(%{record: "commerce:shop"} = seo) do
    told = seo |> list() |> kept_to_photo()
    {:reply, :halt, told}
  end

  def call(%{record: "commerce:product"} = seo) do
    told = %{seo | var_docs: docs()} |> product() |> kept_to_photo()
    {:reply, :halt, told}
  end

  def call(%{record: "commerce:collection"} = seo) do
    told = %{seo | var_docs: collection_docs()} |> collection() |> kept_to_photo()
    {:reply, :halt, told}
  end

  def call(seo), do: {:reply, seo}

  defp list(seo) do
    url = plain(seo, "commerce:shop", %{}) || seo.url

    [title, description] = Enum.map([seo.title, seo.description], &ours/1)

    %{
      seo
      | title: title,
        description: description,
        url: url,
        tags: narrowed(seo.params),
        schema: rich(seo, [RichData.list(title, description, url, seo.language)])
    }
  end

  defp ours(text), do: if(text in Pages.first_words(), do: Words.said(text), else: text)

  defp narrowed(params) when is_map(params) do
    if Enum.any?(Listing.parameters(), &is_map_key(params, &1)),
      do: [Seo.stored_tag("meta", %{"name" => "robots"}, "noindex, follow")],
      else: []
  end

  defp narrowed(_no_params), do: []

  defp product(seo) do
    case source(seo) do
      %Source{item: item, product: product, visitor: visitor} ->
        told(seo, item, product, visitor)

      _not_there ->
        seo
    end
  end

  defp source(%{source: %Source{} = source}), do: source

  defp source(%{params: %{"slug" => _slug}} = seo) do
    Source.read(%{
      record: seo.record,
      site_id: seo.site_id,
      language: seo.language,
      params: seo.params,
      current_user: nil,
      held: :no_visit
    })
  end

  defp source(_nothing_named), do: nil

  defp told(seo, item, product, visitor) do
    [text] = product.public_texts

    url =
      plain(%{seo | language: text.language}, "commerce:product", %{"slug" => text.slug}) ||
        seo.url

    base = Address.base(seo.site_id)
    images = for photo <- item.page.photos, do: Seo.absolute(photo.picture.relative_path, base)
    facts = %{url: url, images: images}
    shop = {Words.said("Shop"), plain(seo, "commerce:shop", %{})}

    %{
      seo
      | title: text.seo_title || item.name,
        description: text.seo_description || item.tagline || List.first(item.page.description),
        image: List.first(images),
        type: "product",
        url: url,
        tags: product.id |> Editions.of(visitor) |> Editions.tags(visitor, base),
        vars: vars(item, url),
        schema:
          rich(seo, [
            RichData.product(item, product, visitor, facts),
            RichData.way([shop, {item.name, url}])
          ])
    }
  end

  defp collection(seo) do
    case source(seo) do
      %Source{collection: %{} = group, visitor: visitor} -> grouped(seo, group, visitor)
      _not_there -> seo
    end
  end

  defp grouped(seo, group, visitor) do
    editions = Editions.of(group.row, visitor)
    own = %{seo | language: Editions.nearest(editions, visitor)}
    url = plain(own, "commerce:collection", %{"slug" => group.slug}) || seo.url
    base = Address.base(seo.site_id)
    photo = Groups.photo(group, visitor)
    shop = {Words.said("Shop"), plain(seo, "commerce:shop", %{})}

    %{
      seo
      | title: group.name,
        description: group.note,
        image: photo && Seo.absolute(photo.picture.relative_path, base),
        url: url,
        tags:
          narrowed(seo.params) ++
            Editions.tags(editions, visitor, base),
        vars: %{
          "collection.name" => group.name,
          "collection.note" => group.note,
          "collection.url" => url
        },
        schema:
          rich(seo, [
            RichData.list(group.name, group.note, url, visitor.language),
            RichData.way([shop, {group.name, url}])
          ])
    }
  end

  defp vars(item, url) do
    %{
      "product.name" => item.name,
      "product.tagline" => item.tagline,
      "product.price" => item.price && item.price.now,
      "product.stock" => item.stock,
      "product.url" => url
    }
  end

  defp doc(key, label, help \\ gettext("From the product of the page.")),
    do: %{key: key, label: label, help: help}

  defp collection_docs do
    help = gettext("From the collection of the page.")

    [
      doc("collection.name", gettext("The name of the collection"), help),
      doc("collection.note", gettext("The line under its name"), help),
      doc("collection.url", gettext("Its address"), help)
    ]
  end

  defp docs do
    [
      doc("product.name", gettext("The name of the product")),
      doc("product.tagline", gettext("The line under its name")),
      doc("product.price", gettext("Its price")),
      doc("product.stock", gettext("Whether it is in stock")),
      doc("product.url", gettext("Its address"))
    ]
  end

  defp plain(%{site_id: site_id, language: language}, kind, captures) do
    with address when is_binary(address) <- Address.plain(site_id, kind, language, captures),
         do: Seo.absolute(address, Address.base(site_id))
  end

  defp rich(%{site_id: site_id}, objects) do
    if Settings.get("commerce.storefront.rich_data", site_id),
      do: Enum.reject(objects, &is_nil/1),
      else: []
  end

  defp kept_to_photo(%{site_id: site_id} = seo) do
    if Settings.get("commerce.storefront.share_picture", site_id),
      do: seo,
      else: %{seo | card: false}
  end
end
