# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.CollectionSamples do
  @moduledoc """
  The collections of a sample store (`MishkaCommerce.Dev.Samples`), by hand and by rule, each made through the catalogue's own
  action as the store's owner. They come after the products, which they are filled with.

  A collection is known again by its name in the store's main language. One that waits for a plugin is left out: "Best rated"
  asks for the stars of the reviews, and no plugin that is installed knows them.
  """

  alias Ash.Changeset
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Collection, Variant}
  alias MishkaCommerce.Dev.{Sample, Samples}

  @ways %{{"price", "lt"} => "under", {"option", "has"} => "is"}

  @doc "Makes the collections the store has not yet."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{site_id: site_id} = sample) do
    languages = Languages.site(site_id)
    products = products(sample)
    held = held(site_id)

    {kept, missing} =
      sample
      |> Samples.rows("collections")
      |> Enum.filter(&is_nil(&1["needs_plugin"]))
      |> Enum.map(&Map.put(&1, "name", name(&1, languages)))
      |> Enum.split_with(&(&1["name"] in held))

    Enum.each(missing, &make(&1, languages, products, sample))
    filled = %{made: length(missing), kept: length(kept)}

    sample.progress.(
      "  -> #{sample.store.name}: collections, #{filled.made} made, #{filled.kept} kept"
    )

    filled
  end

  defp name(%{"names" => names}, [main | _others]),
    do: names[main] || names |> Map.values() |> Enum.find(&is_binary/1)

  defp held(site_id) do
    Collection
    |> Ash.Query.select([:name])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> MapSet.new(& &1.name)
  end

  defp products(%{site_id: site_id} = sample) do
    ids =
      Variant
      |> Ash.Query.select([:sku, :product_id])
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Map.new(&{&1.sku, &1.product_id})

    for %{"key" => key, "variants" => [%{"sku" => sku} | _others]} <-
          Samples.rows(sample, "products"),
        into: %{},
        do: {key, ids[sku]}
  end

  defp make(%{"kind" => kind} = row, languages, products, sample) do
    facts = %{
      name: row["name"],
      note: row["note"],
      texts: texts(row, languages),
      kind: kind,
      in_menu: row["in_menu"],
      on_home: row["on_home"],
      hidden: row["hidden"]
    }

    Collection
    |> Changeset.for_create(:create, Map.merge(facts, holds(row, products)),
      tenant: sample.site_id,
      actor: sample.actor
    )
    |> Changeset.force_change_attribute(
      :inserted_at,
      Samples.ago(sample, row["made_days_ago"], :day)
    )
    |> Ash.create!()
  end

  defp texts(%{"names" => names}, languages) do
    for language <- tl(languages), is_binary(names[language]) do
      %{"language" => language, "name" => names[language]}
    end
  end

  defp holds(%{"kind" => "hand", "products" => keys}, products),
    do: %{product_ids: for(key <- keys, id = products[key], do: id)}

  defp holds(%{"rules" => rules}, _products), do: %{rules: Enum.map(rules, &rule/1)}

  defp rule(%{"field" => "stock"}), do: %{"field" => "stock", "op" => "left"}

  defp rule(%{"field" => field, "op" => op, "value" => value}),
    do: %{"field" => field, "op" => Map.get(@ways, {field, op}, op), "value" => value}
end
