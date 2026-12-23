# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Figures do
  @moduledoc """
  The numbers the pages show about discounts: the tiles and the chart above the list, and the uses of one discount day by
  day. Each is read as the person who looks, so nobody counts what they may not see.

  The database counts and sums, and answers a few rows however many uses there are. A sum is of one till, a store and a
  currency it sold in, and is turned into the money of the page at the store's rate of today. One in a currency with no rate
  counts for nothing, and the currency is named. The discounts that brought the most are sorted by the same rates.
  """

  import Ash.Expr
  require Ash.Query

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.{Reader, TimeZones}
  alias MishkaCommerce.Offers.{Discount, DiscountUse}
  alias MishkaCommerce.Store.Helpers.Rates
  alias MishkaCommerce.Store.StoreProfile

  @month 30
  @best 6
  @days Enum.map(1..@month, &:"day_#{&1}")
  @at_once 20
  @many 1_000_000
  @names for i <- 1..@at_once, do: {:"count_#{i}", :"sum_#{i}"}

  @doc """
  The numbers above the discounts, of the store `actor` looks at or, for a master on All stores, of every store: how
  many there are by state, and for the last 30 days the uses, the orders, what those came to and what was given away.
  Money is in the store's currency, or in US dollars at today's rate over several stores. `stores` says how many stores
  that is, nil for one.
  """
  @spec numbers(map()) :: map()
  def numbers(actor) do
    currency = currency(actor)
    uses = month(actor)
    tills = tills(uses, currency)
    used = counted(uses, :given, tills)
    orders = uses |> Ash.Query.distinct(:order_id) |> counted(:sales, tills)
    {rated, others} = Enum.split_with(tills, &rated?(&1, currency))

    Map.merge(standing(actor), %{
      stores: stores(actor),
      uses: Enum.sum_by(used, & &1.count),
      orders: Enum.sum_by(orders, & &1.count),
      sales: summed(orders, currency),
      given: summed(used, currency),
      best: best(rated, currency, actor),
      unrated: others |> Enum.map(& &1.currency) |> Enum.uniq() |> Enum.sort()
    })
  end

  defp stores(%{site_id: nil} = master) do
    StoreProfile
    |> Ash.Query.for_read(:master_read, %{}, Reader.opts(master))
    |> Ash.count!()
  end

  defp stores(_one_store), do: nil

  defp discounts(actor) do
    action = Reader.action(actor.site_id, :list, :master_list)
    Ash.Query.for_read(Discount, action, %{}, Reader.opts(actor))
  end

  defp month(actor) do
    DiscountUse
    |> Ash.Query.for_read(
      Reader.action(actor.site_id, :read, :master_read),
      %{},
      Reader.opts(actor)
    )
    |> Ash.Query.filter(is_nil(returned_at) and inserted_at >= ago(^@month, :day))
  end

  defp currency(%{site_id: nil}), do: "USD"

  defp currency(%{site_id: site_id}),
    do: MishkaCommerce.public_store_profile!(tenant: site_id, authorize?: false).currency

  defp tills(uses, currency) do
    uses
    |> Ash.Query.distinct([:site_id, :currency])
    |> Ash.Query.select([:site_id, :currency])
    |> Ash.read!()
    |> Enum.map(fn %{site_id: site_id, currency: sold_in} ->
      rates = if sold_in != currency, do: Rates.of(site_id)
      %{site_id: site_id, currency: sold_in, rates: rates}
    end)
  end

  defp counted(uses, field, tills) do
    tills
    |> Enum.chunk_every(@at_once)
    |> Enum.flat_map(fn tills ->
      named = Enum.zip(tills, @names)
      found = Ash.aggregate!(uses, Enum.flat_map(named, &aggregates(&1, field)))

      for {till, {count, sum}} <- named,
          do:
            Map.merge(till, %{
              count: found[count],
              amount: found[sum] || Amount.of(till.currency, 0)
            })
    end)
  end

  defp aggregates({%{site_id: site_id, currency: currency}, {count, sum}}, field) do
    own = Ash.Query.filter(DiscountUse, site_id == ^site_id and currency == ^currency)
    [{count, :count, query: own}, {sum, :sum, field: field, query: own}]
  end

  defp summed(tills, currency),
    do:
      tills
      |> Enum.map(&shown(&1.amount, &1, currency))
      |> Enum.reduce(Amount.of(currency, 0), &Money.add!/2)

  defp rated?(till, currency),
    do: match?({:ok, _money}, converted(Amount.of(till.currency, 1), till, currency))

  defp shown(amount, till, currency) do
    case converted(amount || Amount.of(till.currency, 0), till, currency) do
      {:ok, money} -> money
      _no_rate -> Amount.of(currency, 0)
    end
  end

  defp converted(amount, %{currency: currency}, currency), do: {:ok, amount}
  defp converted(_amount, %{rates: nil}, _currency), do: :error
  defp converted(amount, %{rates: rates}, currency), do: Rates.convert(rates, amount, currency)

  defp best([], _currency, _actor), do: []

  defp best(tills, currency, actor) do
    actor
    |> discounts()
    |> Ash.Query.filter(month_uses > 0)
    |> Ash.Query.filter(^of_tills(tills))
    |> Ash.Query.sort([{calc(^worth(tills, currency), type: :float), :desc}, id: :asc])
    |> Ash.Query.limit(@best)
    |> Ash.Query.load([:code, :month_sales, :month_given])
    |> Ash.read!()
    |> Enum.map(fn %{site_id: site_id, currency: sold_in} = discount ->
      till = Enum.find(tills, &match?(%{site_id: ^site_id, currency: ^sold_in}, &1))

      %{
        id: discount.id,
        discount: discount,
        sales: shown(discount.month_sales, till, currency),
        given: shown(discount.month_given, till, currency)
      }
    end)
  end

  defp of_tills(tills) do
    tills
    |> Enum.group_by(& &1.currency, & &1.site_id)
    |> Enum.reduce(expr(false), fn {sold_in, sites}, any ->
      expr(^any or (currency == ^sold_in and site_id in ^sites))
    end)
  end

  defp worth(tills, currency) do
    tills
    |> Enum.group_by(&{&1.currency, rate(&1, currency)}, & &1.site_id)
    |> Enum.reduce(expr(0.0), fn {{sold_in, rate}, sites}, other ->
      expr(
        if currency == ^sold_in and site_id in ^sites,
          do: type(month_sales[:amount], :float) * type(^rate, :float),
          else: ^other
      )
    end)
  end

  defp rate(till, currency) do
    %Money{amount: worth} = shown(Amount.of(till.currency, @many), till, currency)
    worth |> Decimal.div(@many) |> Decimal.to_float()
  end

  @states [:draft, :on, :off, :scheduled, :idle, :used_up, :ended]
  @together [none: :with_none, delivery: :with_delivery, any: :with_any]

  defp standing(actor) do
    states =
      for state <- @states,
          do: {state, :count, query: Ash.Query.filter(Discount, state == ^state)}

    together =
      for {way, name} <- @together,
          do: {name, :count, query: Ash.Query.filter(Discount, together == ^way)}

    found = actor |> discounts() |> Ash.aggregate!(states ++ together)

    %{
      states: Map.take(found, @states),
      together: Map.new(@together, fn {way, name} -> {way, found[name]} end)
    }
  end

  @doc """
  The uses of one discount for each of the last 30 days, today last: `[{~D[2026-12-22], 3}, ...]`. A day is the store's.
  """
  @spec by_day(struct(), keyword()) :: [{Date.t(), non_neg_integer()}]
  def by_day(%Discount{id: id, site_id: site_id}, opts) do
    today = TimeZones.today(site_id)
    days = today |> Date.add(1 - @month) |> Date.range(today) |> Enum.zip(@days)

    counts =
      for {day, name} <- days,
          do: {name, :count, query: Ash.Query.filter(DiscountUse, day == ^day)}

    found =
      DiscountUse
      |> Ash.Query.for_read(:of_discount, %{discount_id: id}, [tenant: site_id] ++ opts)
      |> Ash.Query.filter(inserted_at >= ago(^(@month + 1), :day))
      |> Ash.aggregate!(counts)

    for {day, name} <- days, do: {day, found[name]}
  end
end
