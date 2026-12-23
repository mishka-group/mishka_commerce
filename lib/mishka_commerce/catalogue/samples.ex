# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Samples do
  @moduledoc """
  The products of a sample store (`MishkaCommerce.Dev.Samples`), each made and set live through the
  catalogue's own actions, as the store's owner.

  A product is known again by the SKU of its first variant. The design has no photos, so each gets one
  or two of the pictures the CMS's own seed put in the site's library. A site with no picture gets its
  products as drafts, since none goes live without one.

  The matcha store's starter set is a set: its parts are the tea, the whisk, the scoop and the first bowl.
  Kiln's teapot is sold ahead. A language with no name in the design is not translated yet, and one with no description is a
  draft. The design writes both in the products' own words.
  """

  require Ash.Query

  alias MishkaCmsCore.Runtime.{Languages, Media}
  alias MishkaCommerce.Catalogue.Variant
  alias MishkaCommerce.Dev.{Sample, Samples}
  alias MishkaCommerce.Helpers.TimeZones

  @variant ["sku", "price_minor", "compare_at_minor", "cost_minor", "weight_grams"]
  @sets %{"MD-SET-1" => ["MD-MAT-30", "MD-CHS", "MD-CSK", "MD-CWN-SHI"]}
  @ahead %{"teapot" => 21}

  @doc "Makes the products the store has not yet, its sets last."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{site_id: site_id} = sample) do
    pictures = pictures(site_id)
    held = held(site_id)

    {kept, missing} = sample |> Samples.rows("products") |> Enum.split_with(&(sku(&1) in held))

    missing
    |> Enum.with_index()
    |> Enum.sort_by(fn {row, _index} -> is_map_key(@sets, sku(row)) end)
    |> Enum.each(fn {row, index} -> make(row, chosen(pictures, index), sample) end)

    filled = %{made: length(missing), kept: length(kept)}

    sample.progress.(
      "  -> #{sample.store.name}: products, #{filled.made} made, #{filled.kept} kept"
    )

    filled
  end

  defp sku(%{"variants" => [%{"sku" => sku} | _others]}), do: sku

  defp held(site_id) do
    Variant
    |> Ash.Query.select([:sku])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> MapSet.new(& &1.sku)
  end

  defp make(row, pictures, sample) do
    opts = [tenant: sample.site_id, actor: sample.actor]

    row
    |> facts(pictures, sample)
    |> MishkaCommerce.create_product!(opts)
    |> publish(row["status"], pictures, opts)
  end

  defp publish(product, "live", [_photo | _more], opts),
    do: MishkaCommerce.publish_product!(product, %{}, opts)

  defp publish(product, _draft, _pictures, _opts), do: product

  defp facts(row, pictures, sample) do
    content = %{
      texts: texts(row, sample.site_id),
      options: options(row),
      variants: Enum.map(row["variants"], &variant(&1, row["options"])),
      photos: Enum.map(pictures, &%{media_id: &1}),
      parts: parts(sku(row), sample.site_id)
    }

    Map.merge(
      %{type: row["type"], customs_code: row["customs_code"], content: content},
      sold_out(row, sample.site_id)
    )
  end

  defp sold_out(%{"key" => key}, site_id) when is_map_key(@ahead, key) do
    %{
      sold_out_way: :pre_order,
      pre_order_ship_by: Date.add(TimeZones.today(site_id), @ahead[key]),
      pre_order_cap: 40
    }
  end

  defp sold_out(%{"sold_out_way" => "tell_me"}, _site_id), do: %{sold_out_way: :tell_me}
  defp sold_out(_row, _site_id), do: %{}

  defp texts(row, site_id) do
    for {language, %{"name" => name} = text} <- row["texts"],
        is_binary(name) and language in Languages.site(site_id) do
      %{
        language: language,
        name: name,
        tagline: text["tagline"],
        description: text["description"],
        state: if(text["description"], do: :live, else: :draft)
      }
    end
  end

  defp options(%{"options" => names, "variants" => variants}) do
    names
    |> Enum.with_index()
    |> Enum.map(fn {name, index} ->
      %{name: name, values: variants |> Enum.map(&Enum.at(&1["options"], index)) |> Enum.uniq()}
    end)
  end

  defp variant(row, names) do
    row
    |> Map.take(@variant)
    |> Map.new(fn {key, value} -> {String.to_existing_atom(key), value} end)
    |> Map.put(:option_values, names |> Enum.zip(row["options"]) |> Map.new())
  end

  defp parts(sku, site_id) do
    skus = Map.get(@sets, sku, [])

    Variant
    |> Ash.Query.filter(sku in ^skus)
    |> Ash.Query.select([:id])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(&%{part_variant_id: &1.id, quantity: 1})
  end

  defp chosen([], _index), do: []

  defp chosen(ids, index) do
    ids |> Stream.cycle() |> Enum.slice(index, rem(index, 2) + 1) |> Enum.uniq()
  end

  defp pictures(site_id) do
    Media
    |> Ash.Query.for_read(:read, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.filter(type == :images)
    |> Ash.Query.select([:id, :name])
    |> Ash.Query.sort(:name)
    |> Ash.read!(page: false)
    |> Enum.map(& &1.id)
  end
end
