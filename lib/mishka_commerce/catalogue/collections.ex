# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Collections do
  @moduledoc """
  What is in a collection (`MishkaCommerce.Catalogue.Collection`), asked of the database at the moment it matters: a list, a
  count, the site and a discount ask the same question, so none has a copy that is old (ADR 0032).

  A collection by hand holds what a person put in it, drafts too. One by a rule holds the live products that fit.
  `holding/1` is that as an Ash expression over a product, `query/2` the products in the collection's own order.

  Everything here reads as the system: who may ask is the caller's to decide, by the policies of the collection they read.
  A page hands it a collection the person was given.

  A count asks for what fits and never for the order, and stops at a thousand: `{:exact, 18}` or `{:at_least, 1000}`, so a
  collection of a whole store costs no more than one of a shelf. A page asks it after it is drawn
  (`MishkaCommerceWeb.Shared.Counting`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  import Ash.Expr
  require Ash.Query

  alias Ash.Query
  alias Ash.Query.Combination
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Collection, CollectionFields, CollectionItem, Product}
  alias MishkaCommerce.Conditions
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Stock.Preparations.OnTheSite

  @at_once 20
  @most 1_000
  @flags for i <- 1..@at_once, do: :"flag_#{i}"
  @just_outside 4

  @typedoc "How many there are, or that there are at least that many."
  @type count :: {:exact, non_neg_integer()} | {:at_least, pos_integer()}

  @typedoc "All that is in a collection, or what the site shows of it."
  @type which :: :all | :shown

  ## One collection

  @doc "The expression over a product that is true for what is in `collection`."
  @spec holding(Collection.t()) :: term()
  def holding(%{kind: :hand, id: id}), do: expr(exists(collection_items, collection_id == ^id))

  def holding(%{kind: :rule, rules: rules, match: match, site_id: site_id}),
    do: expr(status == :live and ^Conditions.joined(rules, CollectionFields, site_id, match))

  @doc """
  The products in `collection`, in its order, as a query of the system: for the admin alone, as it has every field, the drafts,
  and a hidden collection's too. The site asks `MishkaCommerce.public_products_in_collection/3`.
  """
  @spec query(Collection.t()) :: Query.t()
  def query(%{site_id: site_id} = collection) do
    site_id
    |> products()
    |> Query.filter(^holding(collection))
    |> in_order(collection)
  end

  defp products(site_id),
    do: Query.for_read(Product, :read, %{}, tenant: site_id, authorize?: false)

  @doc """
  How many products are in `collection`, or with `:shown` how many the site shows of it, which is none of a hidden one. It
  counts to `most` and no further; `:every` counts them all, for a file.
  """
  @spec count(Collection.t(), which(), pos_integer() | :every) :: count()
  def count(collection, which \\ :all, most \\ @most)
  def count(%{hidden: true}, :shown, _most), do: {:exact, 0}

  def count(%{site_id: site_id} = collection, which, most),
    do: site_id |> products() |> Query.filter(^seen(collection, which)) |> upto(most)

  defp seen(collection, :all), do: holding(collection)

  defp seen(%{site_id: site_id} = collection, :shown),
    do: expr(^holding(collection) and ^OnTheSite.shown(site_id))

  defp upto(query, :every), do: {:exact, Ash.count!(query)}

  defp upto(query, most) do
    case query |> Query.limit(most + 1) |> Ash.count!() do
      count when count > most -> {:at_least, most}
      count -> {:exact, count}
    end
  end

  @doc """
  A query of products put in the order of `collection`, which is the order of the site. An order by name is by the name in
  `language`, the main one of the site when not said.
  """
  @spec in_order(Query.t(), Collection.t(), String.t() | nil) :: Query.t()
  def in_order(query, collection, language \\ nil),
    do: Query.sort(query, order(collection, language))

  defp order(%{sort: :name, site_id: site_id}, language),
    do: [{:name_in, {%{language: language || main(site_id)}, :asc_nils_last}}, {:id, :asc}]

  defp order(%{sort: sort} = collection, _language), do: by(sort, collection) ++ [id: :asc]

  defp by(:by_hand, %{id: id}), do: [{:place_in, {%{collection_id: id}, :asc_nils_last}}]

  defp by(:best, %{site_id: site_id}),
    do: [{:sold_lately, {%{site_id: site_id}, :asc}}, {:published_at, :desc_nils_last}]

  defp by(:newest, _collection), do: [published_at: :desc_nils_last, inserted_at: :desc]
  defp by(:price_up, _collection), do: [price_from_worth: :asc_nils_last]
  defp by(:price_down, _collection), do: [price_from_worth: :desc_nils_last]

  defp main(site_id), do: hd(Languages.site(site_id))

  @doc """
  Rows of products (`MishkaCommerce.Catalogue.CollectionRow`) kept to what is in the collection `id`, in its order, as `actor` may
  read that collection. None for one that is not theirs.
  """
  @spec rows(Query.t(), String.t(), map()) :: Query.t()
  def rows(query, id, %{site_id: site_id} = actor) do
    Collection
    |> Query.for_read(Reader.action(site_id, :list, :master_list), %{}, Reader.opts(actor))
    |> Query.filter(id == ^id)
    |> Ash.read_one!()
    |> case do
      nil ->
        Query.filter(query, false)

      %{site_id: site_id} = collection ->
        query
        |> Query.filter(site_id == ^site_id and exists(product, ^holding(collection)))
        |> in_order(collection)
    end
  end

  @doc """
  For a collection by a rule: how many live products the store has, how many fit, and how many each rule fits alone, in the
  order of the rules. What fits is counted as `count/3` does.
  """
  @spec fits(Collection.t()) :: %{live: non_neg_integer(), all: count(), each: [count()]}
  def fits(%{rules: rules, site_id: site_id} = collection) do
    live = live(site_id)

    %{
      live: Ash.count!(live),
      all: count(collection),
      each:
        for(
          rule <- rules,
          do: live |> Query.filter(^CollectionFields.holds(rule, site_id)) |> upto(@most)
        )
    }
  end

  defp live(site_id), do: site_id |> products() |> Query.filter(status == :live)

  @doc """
  The live products that miss one rule and fit all the others, at most #{@just_outside}, each with the rule it misses. None while
  one rule is enough, or there is only one.
  """
  @spec just_outside(Collection.t()) :: [{Product.t(), map()}]
  def just_outside(%{kind: :rule, match: :all, rules: [_one, _two | _more] = rules} = collection) do
    %{site_id: site_id} = collection
    named = Enum.zip(@flags, rules)
    held = Enum.map(rules, &CollectionFields.holds(&1, site_id))

    site_id
    |> live()
    |> Query.filter(^missing_one(held))
    |> flagged(Enum.zip(@flags, held))
    |> in_order(%{collection | sort: :newest})
    |> Query.limit(@just_outside)
    |> Query.load([:listed])
    |> Ash.read!()
    |> Enum.map(&{&1, missed(&1, named)})
  end

  def just_outside(_one_is_enough), do: []

  defp missing_one(held) do
    held
    |> Enum.with_index()
    |> Enum.map(fn {missed, index} ->
      held
      |> List.delete_at(index)
      |> Enum.reduce(expr(not (^missed)), fn holds, all -> expr(^all and ^holds) end)
    end)
    |> Enum.reduce(fn one, any -> expr(^any or ^one) end)
  end

  defp flagged(query, flags) do
    Enum.reduce(flags, query, fn {name, expression}, query ->
      Query.calculate(query, name, :boolean, expression)
    end)
  end

  defp missed(%{calculations: flags}, named),
    do: Enum.find_value(named, fn {name, rule} -> flags[name] != true && rule end)

  @doc "Which place a product has in a collection kept by hand, counted from 0, or nil when it is not in it."
  @spec place_of(Collection.t(), String.t()) :: non_neg_integer() | nil
  def place_of(%{id: id, site_id: site_id}, product_id) do
    items = Query.filter(CollectionItem, collection_id == ^id)
    opts = [tenant: site_id, authorize?: false]

    case items |> Query.filter(product_id == ^product_id) |> Ash.read_one!(opts) do
      nil -> nil
      %{position: position} -> items |> Query.filter(position < ^position) |> Ash.count!(opts)
    end
  end

  ## Many collections

  @doc """
  The first `count` products of each of `collections`, by the id of the collection, as `Product` with its `listed`: one query
  for which they are and one read of them, whatever the number of collections. With `:shown` those the site shows.
  """
  @spec first([Collection.t()], pos_integer(), which()) :: %{String.t() => [Product.t()]}
  def first(collections, count, which \\ :all) do
    collections
    |> Enum.group_by(& &1.site_id)
    |> Enum.flat_map(fn {site_id, collections} ->
      first_of(site_id, collections, count, which)
    end)
    |> Map.new()
  end

  @doc """
  Up to `count` products the site shows that share a collection with `product`, in the order of its collections and of each of them: what
  the shop shows beside it once nothing more was bought together with it. A hidden collection says nothing to a buyer, so it
  counts for nothing here. Each is a `Product` with its `listed`; the shop, which reads them as its visitor, takes the ids alone
  (`beside_ids/2`).
  """
  @spec beside(Product.t(), pos_integer()) :: [Product.t()]
  def beside(%{site_id: site_id} = product, count) do
    ids = beside_ids(product, count)
    products = listed(ids, site_id)
    Enum.map(ids, &products[&1])
  end

  @doc "The ids of `beside/2`, in its order."
  @spec beside_ids(Product.t(), pos_integer()) :: [String.t()]
  def beside_ids(%{id: id, site_id: site_id}, count) do
    collections =
      [id] |> of_products(site_id) |> Map.get(id, []) |> Enum.reject(& &1.hidden)

    found =
      site_id
      |> first_ids(in_their_order(collections), count + 1, :shown)
      |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))

    collections
    |> Enum.flat_map(&Map.get(found, &1.id, []))
    |> Enum.reject(&(&1 == id))
    |> Enum.uniq()
    |> Enum.take(count)
  end

  @doc """
  The id of the product that lends its photo to each of `collections`, all of one store and as a visitor reads them, by the id of
  the collection: the first by hand, the newest of one a rule fills. The order of such a one may weigh every product of the
  store, which a picture is not worth.
  """
  @spec faces([Collection.t()], String.t(), String.t()) :: %{String.t() => String.t()}
  def faces(collections, site_id, language) do
    site_id
    |> first_ids(
      for(one <- ruled(collections, site_id), do: {one, face(one, language)}),
      1,
      :shown
    )
    |> Map.new()
  end

  defp face(%{kind: :hand} = collection, language), do: order(collection, language)
  defp face(%{kind: :rule}, _language), do: [published_at: :desc_nils_last, id: :asc]

  defp ruled(collections, site_id) do
    rules = for(%{kind: :rule, id: id} <- collections, do: id) |> with_rules(site_id)

    Enum.flat_map(collections, fn
      %{kind: :hand} = one -> [one]
      %{id: id} -> List.wrap(rules[id])
    end)
  end

  defp with_rules([], _site_id), do: %{}

  defp with_rules(ids, site_id),
    do: site_id |> every() |> Query.filter(id in ^ids) |> Ash.read!() |> Map.new(&{&1.id, &1})

  defp in_their_order(collections), do: Enum.map(collections, &{&1, order(&1, nil)})

  defp first_of(site_id, collections, count, which) do
    pairs = first_ids(site_id, in_their_order(collections), count, which)
    products = pairs |> Enum.map(&elem(&1, 1)) |> Enum.uniq() |> listed(site_id)
    Enum.group_by(pairs, &elem(&1, 0), &products[elem(&1, 1)])
  end

  defp listed([], _site_id), do: %{}

  defp listed(ids, site_id) do
    site_id
    |> products()
    |> Query.filter(id in ^ids)
    |> Query.load([:listed])
    |> Ash.read!()
    |> Map.new(&{&1.id, &1})
  end

  defp first_ids(_site_id, [], _count, _which), do: []

  defp first_ids(site_id, ordered, count, which) do
    [base | more] =
      Enum.map(ordered, fn {%{id: id} = collection, order} ->
        [
          filter: expr(site_id == ^site_id and ^seen(collection, which)),
          sort: order,
          limit: count,
          calculations: %{held_by: calc(^id, type: :string)}
        ]
      end)

    site_id
    |> products()
    |> Query.combination_of([Combination.base(base) | Enum.map(more, &Combination.union_all/1)])
    |> Query.select([:id])
    |> Query.calculate(:held_by, :string, expr(^combinations(:held_by)))
    |> Ash.read!()
    |> Enum.map(&{&1.calculations.held_by, &1.id})
  end

  @doc """
  How many collections `actor`'s store has or, for a master on All stores, every store: in all, of each kind, and hidden.
  """
  @spec counts(map()) :: %{atom() => non_neg_integer()}
  def counts(%{site_id: site_id} = actor) do
    opts = Reader.opts(actor)

    Collection
    |> Query.for_read(Reader.action(site_id, :list, :master_list), %{}, opts)
    |> Ash.aggregate!(
      [
        {:all, :count, []},
        {:hand, :count, query: [filter: [kind: :hand]]},
        {:rule, :count, query: [filter: [kind: :rule]]},
        {:hidden, :count, query: [filter: [hidden: true]]}
      ],
      opts
    )
  end

  @doc """
  How many live products are in no collection, of the store or, for a master on All stores, of every store, as `opts` (`tenant:`
  and `actor:`) may read them.
  """
  @spec loose(keyword(), pos_integer() | :every) :: count()
  def loose(opts, most \\ @most) do
    site_id = opts[:tenant]

    Product
    |> Query.for_read(Reader.action(site_id, :read, :master_read), %{}, opts)
    |> Query.filter(status == :live and ^in_none(site_id))
    |> upto(most)
  end

  @doc "The expression over a product that is true for one in no collection of its store, or of every store with nil."
  @spec in_none(String.t() | nil) :: term()
  def in_none(site_id) do
    site_id
    |> by_rule()
    |> Enum.map(&expr(site_id == ^&1.site_id and ^holding(&1)))
    |> Enum.reduce(
      expr(not exists(collection_items, is_nil(collection.removed_at))),
      fn holding, none -> expr(^none and not (^holding)) end
    )
  end

  defp by_rule(site_id), do: site_id |> every() |> Query.filter(kind == :rule) |> Ash.read!()

  defp every(site_id) do
    Collection
    |> Query.for_read(:list, %{}, tenant: site_id, authorize?: false)
    |> Reader.over(site_id)
    |> Query.sort(inserted_at: :asc, id: :asc)
  end

  @doc "What of its store a filter means by the id of a collection: the expression over a product, false for an unknown one."
  @spec in_one(String.t(), String.t() | nil) :: term()
  def in_one(id, site_id) do
    case Ecto.UUID.cast(id) do
      {:ok, id} -> id |> found(site_id) |> of_its_store()
      :error -> expr(false)
    end
  end

  defp found(id, site_id), do: site_id |> every() |> Query.filter(id == ^id) |> Ash.read_one!()

  defp of_its_store(nil), do: expr(false)

  defp of_its_store(%{site_id: site_id} = collection),
    do: expr(site_id == ^site_id and ^holding(collection))

  ## What products are in

  @doc """
  The collections each of the products `ids` of a store is in, hidden ones too, by the product's id. A product in none, or
  of another store, is not a key.
  """
  @spec of_products([String.t()], String.t()) :: %{String.t() => [Collection.t()]}
  def of_products([], _site_id), do: %{}

  def of_products(ids, site_id) do
    collections = site_id |> every() |> Ash.read!()
    {hand, rule} = Enum.split_with(collections, &(&1.kind == :hand))
    pairs = by_hand(ids, hand, site_id) ++ by_rules(ids, rule, site_id)

    for %{id: id} = collection <- collections, {product_id, ^id} <- pairs, reduce: %{} do
      found -> Map.update(found, product_id, [collection], &(&1 ++ [collection]))
    end
  end

  @doc """
  The automatic collections of the store, each with whether the product is in it now, in the order they were made. The
  records have `listed`, for the words of their rules.
  """
  @spec automatic(String.t(), String.t()) :: [{Collection.t(), boolean()}]
  def automatic(product_id, site_id) do
    collections =
      site_id |> every() |> Query.filter(kind == :rule) |> Query.load(:listed) |> Ash.read!()

    holding = for {_product, id} <- by_rules([product_id], collections, site_id), do: id
    Enum.map(collections, &{&1, &1.id in holding})
  end

  defp by_hand(_ids, [], _site_id), do: []

  defp by_hand(ids, _some, site_id) do
    CollectionItem
    |> Query.filter(product_id in ^ids)
    |> Query.select([:product_id, :collection_id])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(&{&1.product_id, &1.collection_id})
  end

  defp by_rules(ids, collections, site_id) do
    collections
    |> Enum.chunk_every(@at_once)
    |> Enum.flat_map(fn collections ->
      named = Enum.zip(@flags, collections)

      site_id
      |> products()
      |> Query.filter(id in ^ids)
      |> Query.select([:id])
      |> flagged(for({name, collection} <- named, do: {name, holding(collection)}))
      |> Ash.read!()
      |> Enum.flat_map(&fitting(&1, named))
    end)
  end

  defp fitting(%{id: id, calculations: flags}, named),
    do: for({name, collection} <- named, flags[name] == true, do: {id, collection.id})

  @doc "The ids of the collections each product is in (`of_products/2`), for the lines of a cart."
  @spec ids_of([String.t()], String.t()) :: %{String.t() => [String.t()]}
  def ids_of(product_ids, site_id) do
    product_ids
    |> of_products(site_id)
    |> Map.new(fn {id, collections} -> {id, Enum.map(collections, & &1.id)} end)
  end

  @doc """
  The collections of a store to pick from, `{name, id}` by name, for who makes a discount or filters the products. With
  `:hand` those a person fills alone.
  """
  @spec names(String.t() | nil, :all | :hand) :: [{String.t(), String.t()}]
  def names(site_id, which \\ :all)
  def names(nil, _which), do: []

  def names(site_id, which) do
    site_id
    |> every()
    |> Query.filter(^which == :all or kind == :hand)
    |> Query.unset(:sort)
    |> Query.sort(:name)
    |> Ash.read!()
    |> Enum.map(&{&1.name, &1.id})
  end

  @doc "What a list of products can be narrowed to, given its state: in none, or in one of the store's. All stores share none."
  @spec choices(map()) :: [{String.t(), String.t()}]
  def choices(%{current_user: %{site_id: site_id}}),
    do: [{gettext("In no collection"), "none"} | names(site_id)]

  @doc "Whether the store has every one of these collections."
  @spec known?([String.t()], String.t()) :: boolean()
  def known?(ids, site_id) do
    ids = Enum.uniq(ids)
    site_id |> every() |> Query.filter(id in ^ids) |> Ash.count!() == length(ids)
  end
end
