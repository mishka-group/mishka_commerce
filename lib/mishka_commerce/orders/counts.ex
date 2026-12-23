# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Counts do
  @moduledoc """
  How many orders there are in each tab of the list (`MishkaCommerce.Orders.OrderList`), under each mark and in the tiles above it,
  and what was sold today, all in one read, whatever the number of orders:

      Counts.of(user)
      #=> %{"to_ship" => 6, "on_hold" => 1, ..., "all" => 312, "tests" => 2, "today" => 9, "sales" => [%Money{...}]}

  A person of a store counts their own, and a master on All stores every one. Tests are in no number but `"tests"`.

  `worth/2` is the sum beside the filters: what was paid of the orders under each tab, less what went back, in each currency.
  """

  import Ash.Expr

  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Money
  alias MishkaCommerce.Orders.{Order, OrderList}
  alias MishkaCommerce.Store.StoreProfile

  @doc "The numbers of the orders `user` may read."
  @spec of(map()) :: %{String.t() => non_neg_integer() | [Money.t()]}
  def of(%{site_id: site_id} = user) do
    currencies = currencies(user)
    today = OrderList.today(site_id)
    sales = expr(not test and ^today and state != :ended)
    sums = sums(currencies, sales, "sales")

    counted =
      Order
      |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(user))
      |> Ash.aggregate!(OrderList.counts(site_id) ++ sums, Reader.opts(user))

    {sold, numbers} = Map.split(counted, Enum.map(sums, &elem(&1, 0)))

    numbers
    |> Map.new(fn {name, number} -> {to_string(name), number} end)
    |> Map.put("sales", money(currencies, sold, "sales"))
  end

  @doc """
  What the orders of `query` were paid and kept, in each currency of the stores `user` reads, for every tab of the list by its name
  and `"all"`. It is one read. A currency with none is left out.
  """
  @spec worth(Ash.Query.t(), map()) :: %{String.t() => [Money.t()]}
  def worth(query, user) do
    currencies = currencies(user)
    tabs = ["all" | OrderList.lanes()]

    sums =
      query
      |> Ash.Query.unset([:sort, :load])
      |> Ash.aggregate!(
        Enum.flat_map(tabs, &sums(currencies, OrderList.under(&1), &1)),
        Reader.opts(user)
      )

    Map.new(tabs, &{&1, money(currencies, sums, &1)})
  end

  @most 20
  @slots Map.new(["sales", "all" | OrderList.lanes()], fn name ->
           {name, Enum.map(1..@most, &:"#{name}_#{&1}")}
         end)

  defp sums(currencies, which, name) do
    for {currency, slot} <- Enum.zip(currencies, @slots[name]) do
      {slot, :sum,
       field: :kept_minor, query: [filter: expr(currency == ^currency and ^which)], default: 0}
    end
  end

  defp money(currencies, sums, name) do
    only? = match?([_one], currencies)

    for {currency, slot} <- Enum.zip(currencies, @slots[name]),
        minor = sums[slot] || 0,
        minor > 0 or only? do
      {:ok, money} = Money.new(minor, currency)
      money
    end
  end

  defp currencies(%{site_id: site_id} = user) do
    StoreProfile
    |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(user))
    |> Ash.Query.select([:currency])
    |> Ash.read!(authorize?: false)
    |> Enum.map(& &1.currency)
    |> Enum.uniq()
    |> Enum.sort()
  end
end
