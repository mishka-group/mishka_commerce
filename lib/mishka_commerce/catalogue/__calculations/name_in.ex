# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0
defmodule MishkaCommerce.Catalogue.Calculations.NameIn do
  @moduledoc """
  The name of a product for who reads in `language`: that of the first text there is in the order of
  `MishkaCommerce.Store.Helpers.ShopLanguages.to_read/2`, and one in a language the site has no more after those. A read over
  every store has no such order: there it is the name in `language`, else the first one written. With `live?: true` only what a
  visitor reads counts, for the order of a list of the shop.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Store.Helpers.ShopLanguages

  @impl true
  def expression(opts, %{tenant: site_id, arguments: %{language: language}}) do
    expr(
      fragment(
        """
        (SELECT t.name FROM mishka_commerce_product_texts t
          WHERE t.product_id = ? AND t.name IS NOT NULL AND (t.state = 'live' OR NOT ?)
          ORDER BY array_position(?::text[], t.language::text), t.inserted_at LIMIT 1)
        """,
        id,
        ^(opts[:live?] == true),
        ^languages(site_id, language)
      )
    )
  end

  defp languages(site_id, language) when is_binary(site_id),
    do: ShopLanguages.to_read(site_id, language)

  defp languages(_every_store, language), do: [language]
end
