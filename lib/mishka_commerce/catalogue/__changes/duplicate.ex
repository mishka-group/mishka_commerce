# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.Duplicate do
  @moduledoc """
  Fills a new product from another of the store: its facts, words, options, variants, photos and parts,
  as a draft. A name ends in "(copy)", a SKU in `-COPY`, with a number when that is taken. The address is a
  new one, the barcodes stay with the product that has them, and no language but the main one is live.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Catalogue.{Product, Sku}
  alias MishkaCommerce.Custom.Fields

  @facts [
    :kind,
    :type,
    :customs_code,
    :tax_kind,
    :count_stock,
    :sold_out_way,
    :pre_order_ship_by,
    :pre_order_cap,
    :set_price_way,
    :set_percent_off,
    :tags,
    :custom,
    :kind_data,
    :icon,
    :color
  ]
  @words [:language, :tagline, :description, :seo_title, :seo_description]
  @variant [
    :option_values,
    :price,
    :compare_at,
    :cost,
    :weight_grams,
    :low_from,
    :active,
    :kind_data
  ]

  @impl true
  def change(%{tenant: site_id} = changeset, _opts, context) do
    opts =
      context
      |> Ash.Context.to_opts()
      |> Keyword.merge(tenant: site_id, load: [:texts, :options, :variants, :photos, :parts])

    case Ash.get(Product, Changeset.get_argument(changeset, :product_id), opts) do
      {:ok, product} -> copied(changeset, product)
      {:error, error} -> Changeset.add_error(changeset, error)
    end
  end

  defp copied(changeset, product) do
    changeset
    |> Changeset.force_change_attributes(Map.take(product, @facts))
    |> Changeset.force_set_argument(:content, content(product))
  end

  defp content(product) do
    fields = :variant |> Fields.of(product.site_id) |> Enum.map(& &1.key)
    values = Map.new(product.variants, &{&1.id, &1.option_values})
    skus = Sku.copies(product.variants, product.site_id)

    %{
      texts: Enum.map(product.texts, &text/1),
      options: Enum.map(product.options, &Map.take(&1, [:name, :values, :looks, :texts])),
      variants: Enum.map(product.variants, &variant(&1, skus[&1.id], fields)),
      photos:
        Enum.map(product.photos, fn photo ->
          photo |> Map.take([:media_id, :alt]) |> Map.put(:variant, values[photo.variant_id])
        end),
      parts: Enum.map(product.parts, &Map.take(&1, [:part_variant_id, :quantity]))
    }
  end

  defp variant(%{custom: custom} = variant, sku, fields) do
    variant
    |> Map.take(@variant)
    |> Map.merge(%{sku: sku, custom: Map.take(custom, fields)})
  end

  defp text(text), do: text |> Map.take(@words) |> Map.put(:name, copy(text.name))

  defp copy(nil), do: nil
  defp copy(name), do: gettext("{$name} (copy)", name: String.slice(name, 0, 100))
end
