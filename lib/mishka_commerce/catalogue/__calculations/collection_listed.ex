# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.CollectionListed do
  @moduledoc """
  What the card of a collection says, worked out for all the cards of a page at once:

      %{count: 18, shown: 16, words: ["Price is under $40"], other: "冬のマグ", unnamed: nil,
        plugins: [{:on, "Rating"}], tiles: [%{photo: "/uploads/…"}, …]}

  `count` is what is in it, drafts of one kept by hand too, and `shown` what the site shows of it. `other` is its name in the
  first other language that has one, and `unnamed` the first language it has none in. `plugins` are those its rules look at, on or
  off in the store. The queries are the same number for six cards and for a hundred
  (`MishkaCommerce.Catalogue.Collections`).
  """

  use Ash.Resource.Calculation

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{CollectionFields, Collections}
  alias MishkaCommerce.Catalogue.Helpers.CollectionWords
  alias MishkaCommerce.Conditions

  @tiles 4

  @impl true
  def load(_query, _opts, _context),
    do: [:site_id, :kind, :match, :rules, :sort, :name, :texts, :inserted_at]

  @impl true
  def calculate(collections, _opts, _context) do
    standings = Collections.standings(collections)
    first = Collections.first(collections, @tiles)
    fields = collections |> Enum.map(& &1.site_id) |> Enum.uniq() |> Map.new(&fields/1)

    Enum.map(collections, fn %{id: id, site_id: site_id, rules: rules} = collection ->
      Map.merge(standings[id], %{
        tiles: Enum.map(first[id] || [], &%{photo: &1.listed.photo}),
        words: Enum.map(rules, &Conditions.words(&1, fields[site_id])),
        plugins: plugins(rules, site_id),
        other: other(collection),
        unnamed: unnamed(collection)
      })
    end)
  end

  defp fields(site_id), do: {site_id, CollectionFields.all(site_id)}

  defp plugins(rules, site_id),
    do:
      for(rule <- rules, plugin = CollectionFields.plugin(rule, site_id), uniq: true, do: plugin)

  defp unnamed(%{site_id: site_id} = collection) do
    [_main | others] = Languages.site(site_id)
    Enum.find(others, &is_nil(CollectionWords.name(collection, &1)))
  end

  defp other(%{site_id: site_id, name: name} = collection) do
    [_main | others] = Languages.site(site_id)

    Enum.find_value(others, fn language ->
      other = CollectionWords.name(collection, language)
      if other != name, do: other
    end)
  end
end
