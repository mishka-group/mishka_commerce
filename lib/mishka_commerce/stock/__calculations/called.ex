# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Calculations.Called do
  @moduledoc """
  What the product of a `MishkaCommerce.Stock.Shelf` is called: its name in the main language of its store, as on every other
  page (`MishkaCommerce.Catalogue.Helpers.Names`), and the first one it was given while it has none in that language.

  The main language is a setting and no column, so a read of one store is told it, and a read over every store is given the
  main language of each.
  """

  use Ash.Resource.Calculation

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Store.StoreProfile

  @impl true
  def expression(_opts, %{tenant: site_id}) when is_binary(site_id) do
    main = Languages.primary(site_id)
    expr(^in_main(expr(language == ^main)) || ^first_given())
  end

  def expression(_opts, _every_store) do
    mains = JSON.encode!(mains())
    main? = expr(language == fragment("(?::text)::jsonb ->> ?::text", ^mains, site_id))
    expr(^in_main(main?) || ^first_given())
  end

  defp in_main(main?) do
    expr(
      first(product.texts,
        field: :name,
        query: [filter: ^main?],
        authorize?: false
      )
    )
  end

  defp first_given do
    expr(
      first(product.texts,
        field: :name,
        query: [filter: expr(not is_nil(name)), sort: [inserted_at: :asc]],
        authorize?: false
      )
    )
  end

  defp mains do
    StoreProfile
    |> Reader.over(nil)
    |> Ash.Query.select([:site_id])
    |> Ash.read!(authorize?: false)
    |> Map.new(&{&1.site_id, Languages.primary(&1.site_id)})
  end
end
