# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.CollectionListed do
  @moduledoc """
  What the card of a collection says of itself, worked out for all the cards of a page at once:

      %{words: ["Price is under $40"], other: "冬のマグ", unnamed: nil, plugins: [{:on, "Rating"}]}

  `other` is its name in the first other language that has one, and `unnamed` the first language it has none in. `plugins` are
  those its rules look at, on or off in the store. How many products are in it is asked apart, once the card is there
  (`MishkaCommerce.Catalogue.Collections.count/3`).
  """

  use Ash.Resource.Calculation

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.CollectionFields
  alias MishkaCommerce.Catalogue.Helpers.CollectionWords
  alias MishkaCommerce.Conditions

  @impl true
  def load(_query, _opts, _context),
    do: [:site_id, :rules, :name, :texts]

  @impl true
  def calculate(collections, _opts, _context) do
    fields = collections |> Enum.map(& &1.site_id) |> Enum.uniq() |> Map.new(&fields/1)

    Enum.map(collections, fn %{site_id: site_id, rules: rules} = collection ->
      %{
        words: Enum.map(rules, &Conditions.words(&1, fields[site_id])),
        plugins: plugins(rules, site_id),
        other: other(collection),
        unnamed: unnamed(collection)
      }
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
