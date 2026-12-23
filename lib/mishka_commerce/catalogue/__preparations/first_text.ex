# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0
defmodule MishkaCommerce.Catalogue.Preparations.FirstText do
  @moduledoc """
  Keeps a read of the live words of products to the ones each product is read by in the action's `language`: the first there are
  in the order of `MishkaCommerce.Store.Helpers.ShopLanguages.to_read/2`. One row at most, in the nearest language, the last
  changed first.

  So a product is found at one address in a language: that of its own words there, or that of the words that stand in for them.
  """

  use Ash.Resource.Preparation

  import Ash.Expr, only: [expr: 1]

  require Ash.Query
  require Ash.Sort

  alias Ash.{Query, Sort}
  alias MishkaCommerce.Store.Helpers.ShopLanguages

  @impl true
  def prepare(%{tenant: site_id} = query, _opts, _context) when is_binary(site_id) do
    case Query.get_argument(query, :language) do
      language when is_binary(language) -> first(query, ShopLanguages.to_read(site_id, language))
      _none -> query
    end
  end

  def prepare(query, _opts, _context), do: query

  @doc "The words in `languages` alone, the nearest first, for a read that loads the words of several products."
  @spec nearest_first(Query.t(), [String.t()]) :: Query.t()
  def nearest_first(query, languages) do
    place = expr(fragment("array_position(?::text[], ?::text)", ^languages, language))

    query
    |> Query.filter(language in ^languages)
    |> Query.sort([{Sort.expr_sort(^place, :integer), :asc}, {:updated_at, :desc}])
  end

  defp first(query, languages) do
    query
    |> nearest_first(languages)
    |> Query.filter(
      not exists(
        product.texts,
        state == :live and
          fragment(
            "array_position(?::text[], ?::text) < array_position(?::text[], ?::text)",
            ^languages,
            language,
            ^languages,
            parent(language)
          )
      )
    )
    |> Query.limit(1)
  end
end
