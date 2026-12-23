# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.OnSale do
  @moduledoc """
  The one door to the two facts a product keeps of its variants and their stock, so that a list of a hundred thousand
  products can be asked by them (ADR 0036):

    * `sold_out`: every variant it sells is sold out, over all the places of the store;
    * `price_from`: the least price of a variant it sells, in the store's one currency.

  Each is what `sold_out_now` and `price_from_now` of `MishkaCommerce.Catalogue.Product` work out, written in the transaction
  that moved the stock or the price, so nobody ever reads one that is late. A product is written only when a fact changed, and
  that counts no version up: nobody edited it. Most sales cross no line, so they read and write nothing here.

  | Who | Calls |
  |---|---|
  | whatever moved the stock of variants (`MishkaCommerce.Stock.Signals.look/2`, a hold and its end) | `of_variants/2` |
  | a save of a product, a new price | `of_products/2` |
  | a save of a set, before its own row is written | `hold_parts/2` |
  | the start of a node, and "check and repair" | `mend_all/0`, `mend/1` |

  ## Two at once

  Two buyers who take the last units of two variants of one product each see the other's as still there. So a caller first
  waits for the products it is about, and only then looks at them. Products that are no sets are taken first and the sets
  after them, each by its id, and every caller has the stock levels it needs before it comes here: call it last, once in a
  transaction. That is the order for all, so no two wait for each other. An action whose event is logged has the lock of the
  store's events before its own row, so a set waits for that one before it holds its parts
  (`MishkaCommerce.Resources.Helpers.EventLock`).

  ## Telemetry

  `[:mishka_cms, :commerce_catalogue, :on_sale_mended]` after a store was set right: `%{products:}`, how many were off, and
  `%{site_id:}`. More than 0 on a store that ran this version before is a write that went past this module.
  """

  require Ash.Query

  import Ash.Expr, only: [expr: 1]

  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Resources.Helpers.EventLock
  alias MishkaCommerce.Store.StoreProfile

  @at_once 500
  @facts [:sold_out, :price_from]
  @mended [:mishka_cms, :commerce_catalogue, :on_sale_mended]

  @doc "Sets right the products of these variants, and the sets they are in."
  @spec of_variants([String.t()], String.t()) :: :ok
  def of_variants([], _site_id), do: :ok

  def of_variants(ids, site_id) do
    whole(fn ->
      products = hold(expr(exists(variants, id in ^ids)), site_id)
      sets = hold(expr(exists(parts, part_variant_id in ^ids)), site_id)
      write(products ++ sets, site_id)
    end)
  end

  @doc "Sets right these products, and the sets their variants are in."
  @spec of_products([String.t()], String.t()) :: :ok
  def of_products([], _site_id), do: :ok

  def of_products(ids, site_id) do
    whole(fn ->
      products = hold(expr(id in ^ids and not exists(parts, true)), site_id)

      sets =
        hold(
          expr(
            (id in ^ids and exists(parts, true)) or
              exists(parts, part_variant.product_id in ^ids)
          ),
          site_id
        )

      write(products ++ sets, site_id)
    end)
  end

  defp whole(fun) do
    {:ok, :ok} = Ash.transact(Product, fun)
    :ok
  end

  @doc "The product with its two facts as they are now, for who saved it and answers it."
  @spec fresh(Product.t()) :: Product.t()
  def fresh(%{id: id, site_id: site_id} = product) do
    now =
      Product
      |> Ash.Query.filter(id == ^id)
      |> Ash.Query.select(@facts)
      |> Ash.read_one!(tenant: site_id, authorize?: false)

    struct!(product, Map.take(now, @facts))
  end

  @doc "Waits for the products of the variants a set is about to be made of, so their stock stands still until it is saved."
  @spec hold_parts([String.t()], String.t()) :: :ok
  def hold_parts([], _site_id), do: :ok

  def hold_parts(variant_ids, site_id) do
    :ok = EventLock.wait(Product, site_id)
    hold(expr(exists(variants, id in ^variant_ids)), site_id)
    :ok
  end

  defp hold(which, site_id) do
    Product
    |> Ash.Query.filter(^which)
    |> Ash.Query.select([:id])
    |> Ash.Query.sort(:id)
    |> Ash.Query.lock("FOR NO KEY UPDATE")
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(& &1.id)
  end

  defp write(held, site_id) do
    case Product |> Ash.Query.filter(id in ^held) |> stale(site_id) do
      [] -> :ok
      products -> products |> Enum.map(& &1.id) |> written(site_id)
    end
  end

  defp written(ids, site_id) do
    Product
    |> Ash.Query.filter(id in ^ids)
    |> Ash.bulk_update!(:system_on_sale, %{},
      strategy: :atomic,
      return_errors?: true,
      notify?: true,
      tenant: site_id,
      authorize?: false
    )

    :ok
  end

  defp stale(query, site_id) do
    query
    |> Ash.Query.filter(sold_out != sold_out_now or is_distinct_from(price_from, price_from_now))
    |> Ash.Query.select([:id, :site_id])
    |> Ash.Query.sort(:id)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  @doc "Which products of a store have a fact that is late: none, unless something wrote past this module."
  @spec off(String.t()) :: [Product.t()]
  def off(site_id), do: stale(Product, site_id)

  @doc "Sets right every product of the store that is off, #{@at_once} in a transaction, and answers how many there were."
  @spec mend(String.t()) :: non_neg_integer()
  def mend(site_id) do
    ids = site_id |> off() |> Enum.map(& &1.id)

    ids |> Enum.chunk_every(@at_once) |> Enum.each(&of_products(&1, site_id))

    products = length(ids)
    :telemetry.execute(@mended, %{products: products}, %{site_id: site_id})
    products
  end

  @doc "Runs at the start of a node, so a store from before these facts has them too: `mend/1` for each, one after the other."
  @spec mend_all() :: :ok
  def mend_all do
    StoreProfile
    |> Ash.Query.set_context(%{shared: %{private: %{multitenancy: :bypass_all}}})
    |> Ash.Query.select([:site_id])
    |> Ash.Query.sort(:site_id)
    |> Ash.read!(authorize?: false)
    |> Enum.each(&mend(&1.site_id))
  end
end
