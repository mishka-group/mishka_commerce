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
  alias MishkaCommerce.Catalogue.{Collections, Product, ProductType, Variant}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Stock
  alias MishkaCommerce.Stock.Shelf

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
  How many products there are in each state, and how many variants are on sale, in four queries whatever
  the number. `all` leaves out the archived. `low` are the live products with a variant that is low or sold
  out, `sold_out` those with nothing left, `waiting` those buyers asked to be told of, `sets` those made of other products, and `low_variants` and `sold_out_variants` their variants. With no
  tenant it counts every store, for a master.
  """
  @spec counts(keyword()) :: %{atom() => non_neg_integer()}
  def counts(opts) do
    states = [:live, :draft, :hidden, :archived]
    counted = for state <- states, do: {state, :count, query: [filter: [status: state]]}

    left = [
      {:low, :count, query: [filter: [status: :live, runs_low: true]]},
      {:sold_out, :count, query: [filter: [status: :live, sold_out: true]]},
      {:waiting, :count, query: [filter: [status: :live, asked_for: true]]},
      {:sets, :count, query: [filter: [is_set: true, status: [not_eq: :archived]]]}
    ]

    products = Product |> read(opts) |> Ash.aggregate!(counted ++ left, opts)

    variants =
      Shelf
      |> read(opts)
      |> Ash.Query.filter(active and product.status == :live)
      |> Ash.aggregate!(
        [
          {:variants, :count, []},
          {:low_variants, :count,
           query: [filter: [state: [in: [:low, :sold_out]], product: [count_stock: true]]]},
          {:sold_out_variants, :count,
           query: [filter: [state: :sold_out, product: [count_stock: true]]]}
        ],
        opts
      )

    {:exact, loose} = Collections.loose(opts, :every)

    products
    |> Map.merge(%{all: products.live + products.draft + products.hidden, loose: loose})
    |> Map.merge(variants)
  end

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
