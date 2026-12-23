# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.RichData do
  @moduledoc """
  What a search engine reads of the shop beside its words (schema.org): a product with its price and whether it is there, and the
  way to it. Every fact in it is one the page itself shows, from the same `MishkaCommerce.Storefront.Item`, in the currency the
  store charges.
  """

  alias MishkaCommerce.Money
  alias MishkaCommerce.Storefront.{Item, Price, Visitor}

  @context "https://schema.org"
  @there %{
    in_stock: "InStock",
    few_left: "InStock",
    pre_order: "PreOrder",
    tell_me: "OutOfStock",
    sold_out: "OutOfStock"
  }

  @doc "The product at `url`, with the prices of all its variants when nobody chose one."
  @spec product(Item.t(), struct(), Visitor.t(), %{url: String.t(), images: [String.t()]}) ::
          map()
  def product(%Item{} = item, product, visitor, %{url: url, images: images}) do
    compact(%{
      "@context" => @context,
      "@type" => "Product",
      "name" => item.name,
      "description" => description(item),
      "image" => images,
      "url" => url,
      "sku" => item.page.sku,
      "gtin" => gtin(item.page.barcode),
      "offers" => offers(item, product, visitor, url)
    })
  end

  defp description(%{page: %{description: []}, tagline: tagline}), do: tagline
  defp description(%{page: %{description: paragraphs}}), do: Enum.join(paragraphs, "\n\n")

  defp gtin(barcode) when is_binary(barcode) do
    if Regex.match?(~r/\A(\d{8}|\d{12,14})\z/, barcode), do: barcode
  end

  defp gtin(_none), do: nil

  defp offers(item, product, visitor, url) do
    case Price.of(visitor, product.public_variants, product.tax_kind) do
      nil -> nil
      price -> price |> offer() |> Map.merge(common(item, price, url)) |> compact()
    end
  end

  defp offer(%{from?: false, amount: amount}),
    do: %{"@type" => "Offer", "price" => number(amount)}

  defp offer(%{amount: amount, most: most}) do
    %{"@type" => "AggregateOffer", "lowPrice" => number(amount), "highPrice" => number(most)}
  end

  defp common(item, price, url) do
    %{
      "priceCurrency" => price.amount.currency,
      "availability" => "#{@context}/#{@there[item.note]}",
      "url" => url
    }
  end

  @doc "An amount as a feed and a search engine write it: `28.00`."
  @spec number(Money.t()) :: String.t()
  def number(%Money{currency: currency} = money),
    do:
      money
      |> Money.amount()
      |> Decimal.round(Money.digits(currency))
      |> Decimal.to_string(:normal)

  @doc "The way to a page: the shop, then what is given, `{name, address}` each."
  @spec way([{String.t(), String.t() | nil}]) :: map() | nil
  def way(steps) do
    case for({name, url} <- steps, is_binary(url), do: {name, url}) do
      [_one] ->
        nil

      steps ->
        %{
          "@context" => @context,
          "@type" => "BreadcrumbList",
          "itemListElement" =>
            for {{name, url}, place} <- Enum.with_index(steps, 1) do
              %{"@type" => "ListItem", "position" => place, "name" => name, "item" => url}
            end
        }
    end
  end

  @doc "A page of the shop that lists products."
  @spec list(String.t(), String.t() | nil, String.t(), String.t()) :: map()
  def list(title, description, url, language) do
    compact(%{
      "@context" => @context,
      "@type" => "CollectionPage",
      "name" => title,
      "description" => description,
      "url" => url,
      "inLanguage" => language
    })
  end

  defp compact(map), do: Map.reject(map, fn {_key, value} -> value in [nil, "", []] end)
end
