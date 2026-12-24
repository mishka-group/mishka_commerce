# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Preparations.Asked do
  @moduledoc """
  Keeps `:public_shelf` to what was asked: the language, the words, the price, the stock and the options, in the order asked.

  A search is made of `MishkaCommerce.Storefront.SearchFunctions`. It looks in the words of the language of the page and nowhere else, in the parts the store chose
  (`commerce.storefront.search_in`), each through an index of its own: the words of a product, its SKUs, its tags. The three are
  put together once and before the products are read, so a search of a hundred thousand products reads what it found and not all,
  in a collection that was filled a moment ago too: there `IS TRUE` keeps PostgreSQL from joining the two, which it would do row by
  row while it knows nothing yet of the collection's size. A tag is looked for as people write it, since the index holds it so.

  The order a visitor asks for takes the place of the collection's own.
  """

  use Ash.Resource.Preparation

  require Ash.Query

  alias Ash.Query
  alias MishkaCommerce.Catalogue.Preparations.InCollection
  alias MishkaCommerce.Settings
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Storefront.Filters

  @search_in "commerce.storefront.search_in"

  @impl true
  def prepare(%{tenant: site_id} = query, _opts, context) when is_binary(site_id) do
    asked =
      Map.put(query.arguments, :reads, ShopLanguages.to_read(site_id, query.arguments.language))

    query
    |> in_language(asked)
    |> found(asked, site_id)
    |> among(asked)
    |> priced(asked)
    |> left(asked)
    |> with_options(asked)
    |> on_sale(asked)
    |> in_collection(asked, context)
    |> in_order(asked)
  end

  def prepare(query, _opts, _context), do: Query.filter(query, false)

  defp in_language(query, %{reads: languages}),
    do: Query.filter(query, exists(texts, language in ^languages and state == :live))

  defp found(query, %{terms: terms} = asked, site_id) when is_list(terms) do
    places = Settings.get(@search_in, site_id)
    codes = asked.codes || []

    known =
      expr(
        fragment(
          """
          ? IN (WITH found AS MATERIALIZED (
            SELECT t.product_id FROM mishka_commerce_product_texts t
            WHERE t.site_id = ? AND t.language = ANY(?) AND t.state = 'live' AND
              mishka_commerce_words(t.language, t.name, t.tagline, t.description)
                @@ mishka_commerce_query(?::text::jsonb, ?::text[], ?) AND NOT EXISTS (
                  SELECT 1 FROM mishka_commerce_product_texts n
                  WHERE n.site_id = t.site_id AND n.product_id = t.product_id AND n.state = 'live' AND
                    array_position(?::text[], n.language::text) < array_position(?::text[], t.language::text)
                )
            UNION ALL
            SELECT v.product_id FROM mishka_commerce_variants v
            WHERE v.site_id = ? AND v.active AND lower(v.sku) = ANY(?)
            UNION ALL
            SELECT p.id FROM mishka_commerce_products p
            WHERE p.site_id = ? AND p.tags && ?
          ) SELECT product_id FROM found)
          """,
          id,
          type(^site_id, :uuid),
          ^asked.reads,
          ^JSON.encode!(terms),
          ^asked.reads,
          ^place(places),
          ^asked.reads,
          ^asked.reads,
          type(^site_id, :uuid),
          ^if("sku" in places, do: codes, else: []),
          type(^site_id, :uuid),
          ^if("tags" in places, do: spelled(codes), else: [])
        )
      )

    if asked[:slug],
      do: Query.filter(query, fragment("(?) IS TRUE", ^known)),
      else: Query.filter(query, ^known)
  end

  defp found(query, _no_search, _site_id), do: query

  defp place(places) do
    case {"name" in places, "text" in places} do
      {true, true} -> "all"
      {true, false} -> "name"
      {false, true} -> "text"
      {false, false} -> nil
    end
  end

  defp spelled(codes),
    do:
      Enum.uniq(
        codes ++ Enum.map(codes, &String.capitalize/1) ++ Enum.map(codes, &String.upcase/1)
      )

  defp among(query, %{among: ids}) when is_list(ids), do: Query.filter(query, id in ^ids)
  defp among(query, _asked), do: query

  defp priced(query, asked), do: between(query, asked[:least], asked[:most])

  defp between(query, nil, nil), do: query

  defp between(query, least, nil),
    do: Query.filter(query, exists(variants, active and price[:amount] >= ^least.amount))

  defp between(query, nil, most), do: Query.filter(query, price_from[:amount] <= ^most.amount)

  defp between(query, least, most) do
    Query.filter(
      query,
      price_from[:amount] <= ^most.amount and
        exists(
          variants,
          active and price[:amount] >= ^least.amount and price[:amount] <= ^most.amount
        )
    )
  end

  defp left(query, %{in_stock: true}), do: Query.filter(query, not sold_out)
  defp left(query, _asked), do: query

  defp with_options(query, %{options: options}) when is_map(options) do
    Enum.reduce(options, query, fn {name, values}, query ->
      with_option(query, name, values)
    end)
  end

  defp with_options(query, _asked), do: query

  defp with_option(%{tenant: site_id} = query, "custom." <> _word = key, values) do
    words = Enum.map(values, &String.downcase/1)

    case Enum.find(Filters.fields(site_id), &(&1.key == key)) do
      nil ->
        Query.filter(query, false)

      %{id: id, record: :variant} ->
        Query.filter(
          query,
          exists(variants, active and exists(field_values, field_id == ^id and words in ^words))
        )

      %{id: id} ->
        Query.filter(query, exists(field_values, field_id == ^id and words in ^words))
    end
  end

  defp with_option(query, name, values) do
    Query.filter(
      query,
      exists(variants, active and fragment("? ->> ? = ANY(?)", option_values, ^name, ^values))
    )
  end

  defp on_sale(query, %{on_sale: true}),
    do: Query.filter(query, exists(variants, active and compare_at[:amount] > price[:amount]))

  defp on_sale(query, _asked), do: query

  defp in_collection(query, %{slug: slug, order: order}, context) when is_binary(slug) do
    within = InCollection.prepare(query, [], context)
    if order == :featured, do: within, else: Query.unset(within, :sort)
  end

  defp in_collection(query, _whole_shop, _context), do: query

  defp in_order(query, %{order: :featured, slug: slug}) when is_binary(slug), do: query

  defp in_order(query, %{order: :best_match, among: ids}) when is_list(ids),
    do: Query.sort(query, [{:place_among, {%{ids: ids}, :asc}}, {:id, :asc}])

  defp in_order(query, %{order: :best_match, terms: terms, reads: languages})
       when is_list(terms) do
    named = %{terms: JSON.encode!(terms), languages: languages}

    Query.sort(query, [{:named_so, {named, :desc}}, {:published_at, :desc_nils_last}, {:id, :asc}])
  end

  defp in_order(query, %{order: :price_up}),
    do: Query.sort(query, price_from_worth: :asc_nils_last, id: :asc)

  defp in_order(query, %{order: :price_down}),
    do: Query.sort(query, price_from_worth: :desc_nils_last, id: :asc)

  defp in_order(query, %{order: :name, language: language}),
    do: Query.sort(query, [{:shown_as, {%{language: language}, :asc_nils_last}}, {:id, :asc}])

  defp in_order(query, _newest),
    do: Query.sort(query, published_at: :desc_nils_last, inserted_at: :desc, id: :asc)
end
