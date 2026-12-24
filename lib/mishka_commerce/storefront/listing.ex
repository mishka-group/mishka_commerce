# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Listing do
  @moduledoc """
  A list of products as a visitor asked for it in an address, and its answer: the shop, a search, a collection, or a block on
  any page.

      Listing.read(visitor, %{"q" => "mug", "max" => "40", "sort" => "price_up"}, per_page: 24)
      #=> %Listing{items: [%Item{}, ...], count: 12, more?: false, ...}

  ## What an address may ask

  | Parameter | Means |
  |---|---|
  | `q` | words of the name, the text, the SKU or the tags, as the store chose |
  | `sort` | `best_match`, `newest`, `price_up`, `price_down`, `name`, and `featured` in a collection |
  | `min`, `max` | the price, in the currency the visitor reads |
  | `stock=1` | only what is there |
  | `option[Size][]=250 ml` | an option of a variant |
  | `page` | from 1 |

  Anything else is not read, and a value that makes no sense is left out, so no address fails and none tells a hidden field.
  What narrows a list is what the store chose (`MishkaCommerce.Storefront.Filters`): one it does not offer is not read either.

  A count stops at #{1_000}: then `at_least?` is true.

  ## A search

  `commerce:search:before_query` may change the words or refuse them, and a plugin that searches by itself
  (`MishkaCommerce.Plugin.SearchSource`) is asked before the shop's own. What it finds is read again as the visitor, so it shows
  nothing they may not see. `MishkaCommerce.Storefront.Tally` counts each search, and whether it found anything.
  """

  use GuardedStruct

  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.{Events, PluginRun, Settings}

  alias MishkaCommerce.Storefront.{
    Filters,
    Item,
    Items,
    Price,
    SearchSources,
    Tally,
    Terms,
    Visitor
  }

  @orders ~w(best_match featured newest price_up price_down name)
  @per_page 24
  @most 1_000
  @deepest 400
  @asked ~w(q sort min max stock option)

  guardedstruct do
    field :items, list(), default: []
    field :count, integer(), default: 0
    field :at_least?, boolean(), default: false, doc: "Whether there are more than `count`."
    field :page, integer(), default: 1
    field :pages, integer(), default: 1
    field :refused, String.t(), doc: "What a plugin said when it stopped the search."

    sub_field :asked, struct() do
      field :q, String.t(), default: ""
      field :sort, atom(), default: :newest
      field :sorts, list(), default: [], doc: "The orders to choose from."
      field :min, String.t()
      field :max, String.t()
      field :stock?, boolean(), default: false
      field :options, map(), default: %{}
      field :narrowed?, boolean(), default: false, doc: "Whether a filter is on."
      field :params, map(), default: %{}, doc: "The address of it, without the page."
    end
  end

  @doc """
  The list. `opts`: `per_page:`, `on_sale:`, `collection:` with the address of one, `count: false` for a block with no pages,
  `log: true` for a search a person made.
  """
  @spec read(Visitor.t(), map(), keyword()) :: t()
  def read(%Visitor{} = visitor, params, opts \\ []) do
    asked = in_address(visitor, params, opts[:collection])

    case searched(asked.q, visitor) do
      {:ok, search} ->
        visitor |> listed(asked, search, page(params), opts) |> logged(visitor, opts)

      {:refuse, sentence} ->
        answer(%{asked: asked, refused: sentence})
    end
  end

  @doc "What an address asks of a list, of a collection when one is named, read as `read/3` reads it, for what draws the choices."
  @spec asked(Visitor.t(), map(), String.t() | nil) :: struct()
  def asked(%Visitor{} = visitor, params, collection \\ nil),
    do: answer(%{asked: in_address(visitor, params, collection)}).asked

  ## What was asked

  defp in_address(visitor, params, collection) do
    params = if is_map(params), do: params, else: %{}
    offered = Filters.offered(visitor.site_id)
    q = Terms.typed(params["q"])
    orders = orders(q, collection)

    asked = %{
      q: q,
      sorts: Enum.map(orders, &String.to_existing_atom/1),
      sort: order(params["sort"], orders),
      min: if("price" in offered, do: amount(visitor, params["min"], :least)),
      max: if("price" in offered, do: amount(visitor, params["max"], :most)),
      stock?: "in_stock" in offered and params["stock"] == "1",
      options: options(params["option"], offered)
    }

    narrowed? = asked.min != nil or asked.max != nil or asked.stock? or asked.options != %{}
    Map.merge(asked, %{narrowed?: narrowed?, params: params_of(asked, orders)})
  end

  defp orders("", nil), do: @orders -- ["best_match", "featured"]
  defp orders("", _collection), do: @orders -- ["best_match"]
  defp orders(_search, _collection), do: @orders -- ["featured"]

  defp order(asked, orders),
    do: String.to_existing_atom(if asked in orders, do: asked, else: hd(orders))

  defp amount(visitor, typed, which) when is_binary(typed) do
    if String.valid?(typed) and Price.limit(visitor, typed, which),
      do: typed |> String.slice(0, 20) |> String.trim()
  end

  defp amount(_visitor, _nothing, _which), do: nil

  defp options(%{} = asked, offered) do
    for {name, values} <- asked,
        ("option:" <> name) in offered,
        chosen = chosen(values),
        chosen != [],
        into: %{},
        do: {name, chosen}
  end

  defp options(_nothing, _offered), do: %{}

  defp chosen(values) do
    values
    |> List.wrap()
    |> Enum.filter(&(is_binary(&1) and &1 != ""))
    |> Enum.map(&String.slice(&1, 0, 40))
    |> Enum.uniq()
    |> Enum.take(24)
  end

  defp params_of(asked, orders) do
    %{
      "q" => if(asked.q != "", do: asked.q),
      "sort" => if(to_string(asked.sort) != hd(orders), do: to_string(asked.sort)),
      "min" => asked.min,
      "max" => asked.max,
      "stock" => if(asked.stock?, do: "1"),
      "option" => if(asked.options != %{}, do: asked.options)
    }
    |> Map.reject(fn {_key, value} -> is_nil(value) end)
  end

  @doc "The parameters of an address a list reads, for a form that keeps the others."
  @spec parameters() :: [String.t()]
  def parameters, do: @asked

  defp page(%{"page" => page}) when is_binary(page) do
    case Integer.parse(page) do
      {number, ""} -> number |> max(1) |> min(@deepest)
      _not_a_number -> 1
    end
  end

  defp page(_first), do: 1

  ## A search

  defp searched("", _visitor), do: {:ok, %{}}

  defp searched(typed, %{site_id: site_id} = visitor) do
    with {:ok, %{query: query}} <-
           PluginRun.ask(
             Events.search_before_query(),
             %{query: typed, language: visitor.language},
             site_id
           ) do
      {:ok, looked_for(Terms.typed(query), visitor)}
    end
  end

  defp looked_for("", _visitor), do: %{among: []}

  defp looked_for(query, %{site_id: site_id} = visitor) do
    case SearchSources.find(query, visitor) do
      {:ok, ids} ->
        %{among: ids}

      :none ->
        same = Settings.get("commerce.storefront.same_words", site_id)
        {:ok, lines} = Terms.same(same)

        %{terms: Terms.query(query, lines), codes: Terms.codes(query)}
    end
  end

  ## What is there

  defp listed(visitor, asked, search, page, opts) do
    per_page = opts[:per_page] || @per_page
    query = query(visitor, asked, search, opts)
    shelf = Ash.Query.load(query, Items.loads(visitor))
    counted? = opts[:count] != false
    page = if counted?, do: page, else: 1
    {found, count, page} = found(shelf, query, page, per_page, counted?)

    answer(%{
      asked: asked,
      items: Items.cards(found, visitor),
      count: min(count, @most),
      at_least?: count > @most,
      page: page,
      pages: pages(count, per_page)
    })
  end

  defp found(shelf, query, 1, per_page, counted?) do
    found = on_page(shelf, 1, per_page)
    there = length(found)
    count = if counted? and there == per_page, do: count(query), else: there
    {found, count, 1}
  end

  defp found(shelf, query, page, per_page, _counted?) do
    count = count(query)
    page = min(page, pages(count, per_page))
    {on_page(shelf, page, per_page), count, page}
  end

  defp on_page(shelf, page, per_page),
    do: Ash.read!(shelf, page: [limit: per_page, offset: (page - 1) * per_page]).results

  defp query(visitor, asked, search, opts) do
    arguments =
      %{
        language: visitor.language,
        least: Price.limit(visitor, asked.min, :least),
        most: Price.limit(visitor, asked.max, :most),
        in_stock: asked.stock?,
        options: asked.options,
        on_sale: opts[:on_sale] == true,
        slug: opts[:collection],
        order: asked.sort
      }
      |> Map.merge(search)

    Product
    |> Ash.Query.for_read(:public_shelf, arguments, Visitor.scope(visitor))
    |> Ash.Query.select(Items.selects())
  end

  defp count(query),
    do: query |> Ash.Query.unset(:sort) |> Ash.Query.limit(@most + 1) |> Ash.count!()

  defp pages(count, per_page) when count > @most, do: max(@deepest, div(@most, per_page))
  defp pages(count, per_page), do: max(div(count + per_page - 1, per_page), 1)

  defp answer(facts) do
    {:ok, listing} = builder(facts)
    listing
  end

  defp logged(%{asked: %{q: q, narrowed?: false}, page: 1} = listing, visitor, opts)
       when q != "" do
    if opts[:log], do: Tally.searched(visitor.site_id, q, listing.items != [])
    listing
  end

  defp logged(listing, _visitor, _opts), do: listing

  @doc "Whether there is a page after this one."
  @spec more?(t()) :: boolean()
  def more?(%__MODULE__{page: page, pages: pages}), do: page < pages

  @doc "The items of a list, for a block that shows a few."
  @spec items(t()) :: [Item.t()]
  def items(%__MODULE__{items: items}), do: items
end
