# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Figures do
  @moduledoc """
  The numbers the pages show about discounts: the tiles and the chart above the list, and the uses of one discount day by
  day. Each is read as the person who looks, so nobody counts what they may not see.
  """

  require Ash.Query

  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Money
  alias MishkaCommerce.Offers.{Discount, DiscountUse}
  alias MishkaCommerce.Store.Helpers.Rates
  alias MishkaCommerce.Store.StoreProfile

  @month 30
  @best 6

  @doc """
  The numbers above the discounts, of the store `actor` looks at or, for a master on All stores, of every store: how
  many there are by state, and for the last 30 days the uses, the orders, what those came to and what was given away.
  Money is in the store's currency, or in US dollars at today's rate over several stores. `stores` says how many stores
  that is, nil for one.
  """
  @spec numbers(map()) :: map()
  def numbers(actor) do
    uses = month(actor)
    currency = currency(actor)
    {rated, others} = Enum.split_with(uses, &rated?(&1, currency))

    %{
      stores: stores(actor),
      states: states(actor),
      together: together(actor),
      uses: length(uses),
      orders: uses |> Enum.uniq_by(& &1.order_id) |> length(),
      sales: uses |> Enum.uniq_by(& &1.order_id) |> summed(& &1.sales_minor, currency),
      given: summed(uses, &given/1, currency),
      best: best(rated, currency, actor),
      unrated: others |> Enum.map(& &1.currency) |> Enum.uniq() |> Enum.sort()
    }
  end

  defp stores(%{site_id: nil} = master) do
    StoreProfile
    |> Ash.Query.for_read(:master_read, %{}, actor: master)
    |> Ash.count!()
  end

  defp stores(_one_store), do: nil

  # A bit of its money has an amount in the currency of the page.
  defp rated?(%{currency: same}, same), do: true

  defp rated?(%{currency: from, site_id: site_id}, currency) do
    with %{} = rates <- Rates.of(site_id),
         {:ok, _money} <- Rates.convert(rates, money(1, from), currency) do
      true
    else
      _no_rate -> false
    end
  end

  defp given(use), do: use.amount_minor + use.delivery_minor

  # The six that brought the most, in the currency of the page.
  defp best(uses, currency, actor) do
    rows =
      uses
      |> Enum.group_by(& &1.discount_id)
      |> Enum.map(fn {id, uses} ->
        %{
          id: id,
          sales: summed(uses, & &1.sales_minor, currency).minor,
          given: summed(uses, &given/1, currency).minor
        }
      end)
      |> Enum.sort_by(& &1.sales, :desc)
      |> Enum.take(@best)

    ids = Enum.map(rows, & &1.id)

    discounts =
      Discount
      |> Ash.Query.for_read(read_action(actor, :master_list, :list), %{}, as(actor))
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.load(:code)
      |> Ash.read!()
      |> Map.new(&{&1.id, &1})

    for %{id: id} = row <- rows, discount = discounts[id], do: Map.put(row, :discount, discount)
  end

  defp read_action(%{site_id: nil}, all, _own), do: all
  defp read_action(_actor, _all, own), do: own

  defp states(actor) do
    query =
      Ash.Query.for_read(Discount, read_action(actor, :master_list, :list), %{}, as(actor))

    counts =
      for state <- [:draft, :on, :off, :scheduled, :used_up, :ended],
          do: {state, :count, query: Ash.Query.filter(Discount, state == ^state)}

    Ash.aggregate!(query, counts)
  end

  defp together(actor) do
    query =
      Ash.Query.for_read(Discount, read_action(actor, :master_list, :list), %{}, as(actor))

    counts =
      for way <- [:none, :delivery, :any],
          do: {way, :count, query: Ash.Query.filter(Discount, together == ^way)}

    Ash.aggregate!(query, counts)
  end

  defp month(actor) do
    DiscountUse
    |> Ash.Query.for_read(read_action(actor, :master_read, :read), %{}, as(actor))
    |> Ash.Query.filter(is_nil(returned_at) and inserted_at >= ago(^@month, :day))
    |> Ash.Query.select([
      :order_id,
      :discount_id,
      :currency,
      :sales_minor,
      :amount_minor,
      :delivery_minor,
      :site_id
    ])
    |> Ash.read!()
  end

  defp as(%{site_id: site_id} = actor), do: [actor: actor, tenant: site_id]

  defp currency(%{site_id: nil}), do: "USD"

  defp currency(%{site_id: site_id}),
    do: MishkaCommerce.public_store_profile!(tenant: site_id, authorize?: false).currency

  defp summed(uses, amount, currency) do
    uses
    |> Enum.group_by(&{&1.site_id, &1.currency}, amount)
    |> Enum.reduce(0, fn {{site_id, from}, minors}, sum ->
      sum + shown(Enum.sum(minors), from, currency, site_id)
    end)
    |> money(currency)
  end

  # In the smallest unit, at the store's rate of today. Nothing when nobody has given a rate.
  defp shown(minor, same, same, _site_id), do: minor

  defp shown(minor, from, currency, site_id) do
    with %{} = rates <- Rates.of(site_id),
         {:ok, money} <- Rates.convert(rates, money(minor, from), currency) do
      money.minor
    else
      _no_rate -> 0
    end
  end

  defp money(minor, currency) do
    {:ok, money} = Money.new(minor, currency)
    money
  end

  @doc """
  The uses of one discount for each of the last 30 days, today last: `[{~D[2026-12-22], 3}, ...]`. A day is the store's.
  """
  @spec by_day(struct(), keyword()) :: [{Date.t(), non_neg_integer()}]
  def by_day(%Discount{id: id, site_id: site_id}, opts) do
    today = TimeZones.today(site_id)
    first = Date.add(today, 1 - @month)

    counts =
      DiscountUse
      |> Ash.Query.for_read(:of_discount, %{discount_id: id}, [tenant: site_id] ++ opts)
      |> Ash.Query.filter(day >= ^first)
      |> Ash.Query.select([:day])
      |> Ash.read!()
      |> Enum.frequencies_by(& &1.day)

    for day <- Date.range(first, today), do: {day, Map.get(counts, day, 0)}
  end
end
