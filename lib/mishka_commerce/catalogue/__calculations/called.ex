# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.Called do
  @moduledoc """
  Whether a text is in the words of a product, in any of its languages and finished or not, or in its type: the search box of
  the products and of the stock. It reads words as the search of the shop does (`MishkaCommerce.Storefront.SearchFunctions`),
  and looks them up once for the whole list.
  """

  use Ash.Resource.Calculation

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Storefront.Terms

  @impl true
  def expression(_opts, %{tenant: site_id, arguments: %{text: text}}) do
    terms = text |> Terms.typed() |> Terms.query([]) |> JSON.encode!()

    expr(
      contains(string_downcase(type), string_downcase(^text)) or
        fragment(
          """
          ? IN (
            SELECT t.product_id FROM mishka_commerce_product_texts t
            WHERE (?::uuid IS NULL OR t.site_id = ?::uuid) AND
              mishka_commerce_words(t.language, t.name, t.tagline, t.description)
                @@ mishka_commerce_query(?::text::jsonb, ?::text[], 'all')
          )
          """,
          id,
          type(^site_id, :uuid),
          type(^site_id, :uuid),
          ^terms,
          ^languages(site_id)
        )
    )
  end

  defp languages(site_id) when is_binary(site_id), do: Languages.site(site_id)
  defp languages(_every_store), do: []
end
