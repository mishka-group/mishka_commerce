# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue do
  @moduledoc """
  What a list of products does with many at once, over the actions of
  `MishkaCommerce.Catalogue.Product` and `MishkaCommerce.Catalogue.Variant`:

      Catalogue.counts(tenant: site_id, actor: admin)
      #=> %{all: 9, live: 9, draft: 1, hidden: 0, archived: 0, variants: 24}

      Catalogue.each_product(ids, :publish, tenant: site_id, actor: admin)
      #=> %{done: [id], refused: [%{id: id, name: "Incense holder", error: %Ash.Error.Invalid{}}]}

  Each row is its own write with its own question to the plugins, so one that is refused stops no
  other, and the person is told which and why. At most 100 rows go at once; more raises, since no page
  asks for them.

  `finish/3` is what follows the save of one product in the editor.

  ## Telemetry

    * `[:mishka_cms, :commerce_catalogue, :many]`, once for each run over many: `%{done:, refused:}` and
      `%{action:, site_id:}`;
    * `[:mishka_cms, :commerce_catalogue, :finished]`, once a saved product went through `finish/3`: `%{counted:}`, the
      variants whose first stock was counted, and `%{live:, site_id:}`, `live` one of `:done`, `:refused`, `:not_asked`.
  """

  require Ash.Query

  alias MishkaCmsCore.Runtime.{Languages, Media}
  alias MishkaCommerce.Catalogue.{Collections, Product, ProductList, ProductType, Variant}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Stock

  @most 100
  @moves [:publish, :unpublish, :hide, :archive, :restore, :destroy]
  @many [:mishka_cms, :commerce_catalogue, :many]
  @finished [:mishka_cms, :commerce_catalogue, :finished]

  @typedoc "What was done, and what was not, by the product's name."
  @type outcome :: %{
          done: [String.t()],
          refused: [%{id: String.t(), name: String.t() | nil, error: term()}]
        }

  @doc """
  How many products there are in each state, and how many variants are on sale, in five queries whatever the number, fast for
  a hundred thousand products: what each keeps of its variants is added up (`MishkaCommerce.Catalogue.OnSale`).

  | Key | Counts |
  |---|---|
  | `live`, `draft`, `hidden`, `archived`, and `all` without the archived | the products of a state |
  | `low`, `sold_out` | live products with a variant that is low or sold out, and with nothing left |
  | `waiting` | live products buyers asked to be told of |
  | `sets` | products made of other products, without the archived |
  | `loose` | live products in no collection |
  | `variants`, `low_variants`, `sold_out_variants` | the variants of the live products |

  With no tenant it counts every store, for a master. Who may not read products counts none, nor their variants.
  """
  @spec counts(keyword()) :: %{atom() => non_neg_integer()}
  def counts(opts) do
    states = for state <- [:live, :draft, :hidden, :archived], do: {state, :count, of(state)}

    facts = [
      {:low, :count, query: [filter: [status: :live, runs_low: true]]},
      {:sold_out, :count, query: [filter: [status: :live, sold_out: true]]},
      {:variants, :sum, [field: :on_sale_variants, default: 0] ++ of(:live)},
      {:low_variants, :sum, [field: :low_variants, default: 0] ++ of(:live)},
      {:sold_out_variants, :sum, [field: :sold_out_variants, default: 0] ++ of(:live)}
    ]

    products = read(Product, opts)
    counted = Ash.aggregate!(products, states ++ facts, opts)
    {:exact, loose} = Collections.loose(opts, :every)

    Map.merge(counted, %{
      all: counted.live + counted.draft + counted.hidden,
      waiting: products |> ProductList.narrow(:mark, "waiting") |> Ash.count!(),
      sets:
        products |> ProductList.narrow(:mark, "sets") |> ProductList.shown(%{}) |> Ash.count!(),
      loose: loose
    })
  end

  defp of(state), do: [query: [filter: [status: state]]]

  defp read(resource, opts),
    do: Ash.Query.for_read(resource, Reader.action(opts[:tenant], :read, :master_read), %{}, opts)

  @doc "How many products `user` may read, the archived too: of their store, or of every store for a master on All stores."
  @spec count(map()) :: non_neg_integer()
  def count(user), do: Product |> read(Reader.opts(user)) |> Ash.count!()

  @doc "The types the products of a person's store have, or of every store for a master on All stores."
  @spec types(map() | nil) :: [String.t()]
  def types(nil), do: []

  def types(%{site_id: site_id} = user) do
    ProductType
    |> Ash.read!(tenant: site_id, actor: user)
    |> Enum.map(& &1.id)
  end

  @doc "Runs a move of the status, or `:destroy`, on each of the products `ids` of one store."
  @spec each_product([String.t()], atom(), keyword()) :: outcome()
  def each_product(ids, action, opts) when action in @moves do
    ids = few!(ids)
    products = Product |> named(opts) |> Ash.Query.filter(id in ^ids) |> Ash.read!(opts)

    products
    |> in_order(ids)
    |> Enum.map(&{&1.id, &1.name_in, move(&1, action, opts)})
    |> outcome(action, opts)
  end

  defp move(product, :destroy, opts), do: Ash.destroy(product, opts)

  defp move(product, action, opts),
    do: Ash.update(product, %{}, Keyword.put(opts, :action, action))

  @doc """
  Saves the prices typed in a list: `%{id:, price_minor:, compare_at_minor:}` for each variant, with the
  `version` it was read with, so a price somebody else changed meanwhile is refused.
  """
  @spec reprice([map()], keyword()) :: outcome()
  def reprice(prices, opts) do
    ids = prices |> Enum.map(& &1.id) |> few!()

    variants =
      Variant
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.load(product: named(Product, opts))
      |> Ash.read!(opts)
      |> Map.new(&{&1.id, &1})

    for %{id: id} = price <- prices, variant = variants[id] do
      seen = %{variant | version: Map.get(price, :version, variant.version)}
      given = Map.take(price, [:price_minor, :compare_at_minor])

      {id, variant.product.name_in, Ash.update(seen, given, Keyword.put(opts, :action, :reprice))}
    end
    |> outcome(:reprice, opts)
  end

  @doc """
  What follows the save of a product: the units on the shelf of its new variants are counted, `stock:` by their option
  values, then it is set live when `live?:`. The save stands whatever these answer, so a product a plugin keeps off the
  site is still saved, as the draft it is.

      Catalogue.finish(product, %{stock: %{%{"Size" => "S"} => 12}, live?: true}, tenant: site_id, actor: admin)
      #=> %{product: %Product{status: :live}, stock: :done, live: :done}

  `stock` and `live` are `:done`, `:not_asked` or `{:refused, error}`.
  """
  @spec finish(Product.t(), %{stock: %{map() => non_neg_integer()}, live?: boolean()}, keyword()) ::
          %{product: Product.t(), stock: step, live: step}
        when step: :done | :not_asked | {:refused, term()}
  def finish(product, %{stock: stock, live?: live?}, opts) do
    counted = count_first(product, stock, opts)
    {product, live} = set_live(product, live?, opts)

    :telemetry.execute(
      @finished,
      %{counted: if(counted == :done, do: map_size(stock), else: 0)},
      %{
        live: if(is_atom(live), do: live, else: :refused),
        site_id: opts[:tenant]
      }
    )

    %{product: product, stock: counted, live: live}
  end

  defp count_first(_product, stock, _opts) when stock == %{}, do: :not_asked

  defp count_first(%{id: product_id}, stock, opts) do
    rows =
      for %{id: id, option_values: values} <- of_product(product_id, opts),
          units = stock[values],
          do: %{id: id, units: units, seen: 0}

    case Stock.count(rows, opts) do
      {:ok, _group_id} -> :done
      {:error, error} -> {:refused, error}
    end
  end

  defp of_product(product_id, opts),
    do: Variant |> Ash.Query.filter(product_id == ^product_id) |> Ash.read!(opts)

  defp set_live(product, false, _opts), do: {product, :not_asked}

  defp set_live(product, true, opts) do
    case Ash.update(product, %{}, Keyword.put(opts, :action, :publish)) do
      {:ok, live} -> {live, :done}
      {:error, error} -> {product, {:refused, error}}
    end
  end

  defp few!(ids) when length(ids) <= @most, do: Enum.uniq(ids)

  defp few!(ids),
    do: raise(ArgumentError, "#{length(ids)} rows at once: #{@most} is the most")

  defp named(resource, opts) do
    [main | _others] = Languages.site(opts[:tenant])
    resource |> Ash.Query.new() |> Ash.Query.load(name_in: %{language: main})
  end

  defp in_order(products, ids) do
    by_id = Map.new(products, &{&1.id, &1})
    for id <- ids, product = by_id[id], do: product
  end

  defp outcome(results, action, opts) do
    done = for {id, _name, result} <- results, not match?({:error, _error}, result), do: id

    refused =
      for {id, name, {:error, error}} <- results, do: %{id: id, name: name, error: error}

    :telemetry.execute(@many, %{done: length(done), refused: length(refused)}, %{
      action: action,
      site_id: opts[:tenant]
    })

    %{done: done, refused: refused}
  end

  @doc """
  The picture of the site's media library at `url`, or nil. Read by the system: who edits a product need not hold the
  permission of the library to use a picture of it.
  """
  @spec picture(String.t(), String.t()) :: Media.t() | nil
  def picture(url, site_id) do
    path = "/" <> String.trim_leading(url, "/")
    paths = [path, String.trim_leading(path, "/")]

    Media
    |> Ash.Query.for_read(:read, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.filter(relative_path in ^paths and type == :images)
    |> Ash.Query.limit(1)
    |> Ash.read_one!(page: false)
  end

  @doc "Whether the store has every one of these products."
  @spec known?([String.t()], String.t()) :: boolean()
  def known?(ids, site_id) do
    ids = Enum.uniq(ids)

    Product
    |> Ash.Query.filter(id in ^ids)
    |> Ash.count!(tenant: site_id, authorize?: false) == length(ids)
  end

  @doc "The names of these products of the store, in the main language, by name. One that is gone is left out."
  @spec names([String.t()], String.t()) :: [String.t()]
  def names([], _site_id), do: []

  def names(ids, site_id) do
    Product
    |> Ash.Query.filter(id in ^ids)
    |> Ash.Query.load(:listed)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(& &1.listed.name)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort()
  end
end
