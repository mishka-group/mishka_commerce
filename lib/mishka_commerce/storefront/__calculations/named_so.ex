# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Calculations.NamedSo do
  @moduledoc """
  How much of a search is in the name a visitor sees of a product: 2 when the words themselves are in it, 1 when they are parts
  of its words, 0 when they are in its text, its SKU or its tags alone.

  The names are looked up once for the whole list, each time through the index of the words, and not one product at a time.
  """

  use Ash.Resource.Calculation

  @impl true
  def expression(_opts, %{tenant: site_id, arguments: %{terms: terms, languages: languages}}) do
    named = &named(site_id, terms, languages, &1)

    expr(
      cond do
        ^named.("called") -> 2
        ^named.("name") -> 1
        true -> 0
      end
    )
  end

  defp named(site_id, terms, languages, place) do
    expr(
      fragment(
        """
        ? IN (
          SELECT t.product_id FROM mishka_commerce_product_texts t
          WHERE t.site_id = ? AND t.language = ANY(?) AND t.state = 'live' AND
            mishka_commerce_words(t.language, t.name, t.tagline, t.description)
              @@ mishka_commerce_query(?::text::jsonb, ?::text[], ?) AND NOT EXISTS (
                SELECT 1 FROM mishka_commerce_product_texts n
                WHERE n.site_id = t.site_id AND n.product_id = t.product_id AND n.state = 'live' AND
                  array_position(?::text[], n.language::text) < array_position(?::text[], t.language::text)
              )
        )
        """,
        id,
        type(^site_id, :uuid),
        ^languages,
        ^terms,
        ^languages,
        ^place,
        ^languages,
        ^languages
      )
    )
  end
end
