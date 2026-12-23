# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.CollectionSamples do
  @moduledoc """
  The collections of a sample store (`MishkaCommerce.Dev.Samples`), by hand and by rule, each made through the catalogue's own
  action as the store's owner. They come after the products, which they are filled with.

  A collection is known again by its name in any language, so that a store that changed its languages gets nothing twice.
  One that waits for a plugin is left out: "Best rated" asks for the stars of the reviews, and no plugin that is installed
  knows them.
  """

  alias Ash.Changeset
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.{Collection, Variant}
  alias MishkaCommerce.Catalogue.Helpers.CollectionWords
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
      |> Enum.split_with(&known?(&1, held))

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
    |> Ash.Query.select([:name, :texts])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.flat_map(
      &[&1.name | Enum.map(&1.texts, fn text -> CollectionWords.word(text, :name) end)]
    )
    |> MapSet.new()
  end

  defp known?(%{"names" => names}, held),
    do: Enum.any?(names, fn {_language, name} -> name in held end)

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
    |> Changeset.for_create(
      :create,
      Map.merge(facts, holds(row, products, sample.store.currency)),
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

  defp holds(%{"kind" => "hand", "products" => keys}, products, _currency),
    do: %{product_ids: for(key <- keys, id = products[key], do: id)}

  defp holds(%{"rules" => rules}, _products, currency),
    do: %{rules: Enum.map(rules, &rule(&1, currency))}

  defp rule(%{"field" => "stock"}, _currency), do: %{"field" => "stock", "op" => "left"}

  defp rule(%{"field" => "price", "value" => amount} = rule, currency) do
    kept = currency |> Amount.of(amount) |> Amount.kept()
    %{"field" => "price", "op" => Map.fetch!(@ways, {"price", rule["op"]}), "value" => kept}
  end

  defp rule(%{"field" => field, "op" => op, "value" => value}, _currency),
    do: %{"field" => field, "op" => Map.get(@ways, {field, op}, op), "value" => value}
end
