# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Samples do
  @moduledoc """
  The products of a sample store (`MishkaCommerce.Dev.Samples`), each made and set live through the
  catalogue's own actions, as the store's owner.

  A product is known again by the SKU of its first variant. Each has the design's icon, and each value of its options the
  design's colour. The product has that of its first variant.

  The design has no photos, and none goes live without one, so each gets a picture the CMS's own seed put in the site's
  library (no portrait and no logo), and a site with no picture gets its products as drafts. Once it is live most give it back, as if it was thrown
  out of the library: they are drawn as the design has them. Every fifth keeps its photo, and the next has one of a single
  variant, so a person sees all there is.

  The matcha store's starter set is a set: its parts are the tea, the whisk, the scoop and the first bowl.
  Kiln's teapot is sold ahead. A language with no name in the design is not translated yet, and one with no description is a
  draft. The design writes both in the products' own words.
  """

  require Ash.Query

  alias MishkaCmsCore.Runtime.{Languages, Media}
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.{Photo, Variant}
  alias MishkaCommerce.Dev.{Sample, Samples}
  alias MishkaCommerce.Helpers.TimeZones

  @variant ["sku", "weight_grams"]
  @amounts ["price", "compare_at", "cost"]
  @photo 0
  @one_variant 1
  @sets %{"MD-SET-1" => ["MD-MAT-30", "MD-CHS", "MD-CSK", "MD-CWN-SHI"]}
  @ahead %{"teapot" => 21}

  # The design writes the options in English only.
  @said %{
    "es" => %{
      "Glaze" => "Esmalte",
      "Ink" => "Tinta",
      "Large" => "Grande",
      "Medium" => "Mediano",
      "Moss" => "Musgo",
      "Oat" => "Avena",
      "Size" => "Tamaño",
      "Small" => "Pequeño"
    },
    "ar" => %{
      "Brass" => "نحاسي",
      "Filter" => "للترشيح",
      "Finish" => "اللون",
      "Gold rim" => "حافة ذهبية",
      "Grind" => "الطحن",
      "Size" => "الحجم",
      "Steel" => "فولاذي",
      "White" => "أبيض",
      "Whole bean" => "حبوب كاملة"
    },
    "ja" => %{
      "Glaze" => "釉薬",
      "Shino white" => "志野の白",
      "Size" => "サイズ",
      "Tenmoku black" => "天目の黒"
    }
  }

  @doc "Makes the products the store has not yet, its sets last."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{site_id: site_id} = sample) do
    pictures = pictures(site_id)
    held = held(site_id)

    {kept, missing} = sample |> Samples.rows("products") |> Enum.split_with(&(sku(&1) in held))

    missing
    |> Enum.with_index()
    |> Enum.sort_by(fn {row, _index} -> is_map_key(@sets, sku(row)) end)
    |> Enum.each(fn {row, index} -> make(row, index, chosen(pictures, index), sample) end)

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

  defp make(row, index, pictures, sample) do
    opts = [tenant: sample.site_id, actor: sample.actor]

    row
    |> facts(index, pictures, sample)
    |> MishkaCommerce.create_product!(opts)
    |> publish(row["status"], pictures, opts)
    |> bare(rem(index, 5), opts)
  end

  defp bare(_product, index, _opts) when index in [@photo, @one_variant], do: :ok

  defp bare(%{id: id}, _index, opts) do
    Photo
    |> Ash.Query.filter(product_id == ^id)
    |> Ash.read!(tenant: opts[:tenant], authorize?: false)
    |> Enum.each(
      &Ash.destroy!(&1,
        action: :destroy,
        tenant: opts[:tenant],
        authorize?: false
      )
    )
  end

  defp publish(product, "live", [_photo | _more], opts),
    do: MishkaCommerce.publish_product!(product, %{}, opts)

  defp publish(product, _draft, _pictures, _opts), do: product

  defp facts(row, index, pictures, sample) do
    main = sample.site_id |> Languages.site() |> hd()

    content = %{
      texts: texts(row, sample.site_id),
      options: options(row, sample.site_id),
      variants:
        Enum.map(row["variants"], &variant(&1, row["options"], main, sample.store.currency)),
      photos: photos(row, rem(index, 5), pictures, main),
      parts: parts(sku(row), sample.site_id)
    }

    Map.merge(
      %{
        type: row["type"],
        icon: row["icon"],
        color: hd(row["variants"])["tile"],
        customs_code: row["customs_code"],
        content: content
      },
      sold_out(row, sample.site_id)
    )
  end

  defp photos(
         %{"options" => [_one | _more] = names, "variants" => [variant | _others]},
         @one_variant,
         [picture | _more_of_them],
         main
       ),
       do: [%{media_id: picture, variant: values(names, variant, main)}]

  defp photos(_row, _index, pictures, _main), do: Enum.map(pictures, &%{media_id: &1})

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

  defp options(%{"options" => names, "variants" => variants}, site_id) do
    [main | others] = Languages.site(site_id)

    names
    |> Enum.with_index()
    |> Enum.map(fn {name, index} ->
      values = variants |> Enum.map(&Enum.at(&1["options"], index)) |> Enum.uniq()

      texts =
        for language <- others do
          values = Map.new(values, &{said(&1, main), said(&1, language)})
          %{language: language, name: said(name, language), values: values}
        end

      looks =
        Map.new(looks(variants, index, values), fn {value, look} -> {said(value, main), look} end)

      %{
        name: said(name, main),
        values: Enum.map(values, &said(&1, main)),
        looks: looks,
        texts: texts
      }
    end)
  end

  defp said(word, language), do: get_in(@said, [language, word]) || word

  defp looks(variants, index, values) do
    for value <- values,
        [tile] <- [tiles(variants, index, value)],
        into: %{},
        do: {value, %{color: tile}}
  end

  defp tiles(variants, index, chosen) do
    for %{"options" => options, "tile" => tile} <- variants,
        Enum.at(options, index) == chosen,
        uniq: true,
        do: tile
  end

  defp variant(row, names, main, currency) do
    amounts = for name <- @amounts, amount = row[name], do: {name, Amount.of(currency, amount)}

    row
    |> Map.take(@variant)
    |> Enum.concat(amounts)
    |> Map.new(fn {key, value} -> {String.to_existing_atom(key), value} end)
    |> Map.put(:option_values, values(names, row, main))
  end

  defp values(names, %{"options" => values}, main) do
    names
    |> Enum.zip(values)
    |> Map.new(fn {name, value} -> {said(name, main), said(value, main)} end)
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
    |> Enum.reject(&String.starts_with?(&1.name, ["avatar-", "mishka-logo"]))
    |> Enum.map(& &1.id)
  end
end
