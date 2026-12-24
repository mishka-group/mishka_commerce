# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Rebuilding do
  @moduledoc """
  Counts the days of a store again from its orders and their history, and writes what had drifted. Every night it does so for
  yesterday and today of every store (`nightly/0`), and `rebuild/3` for any days, as after an import.

  The totals move in the transaction of the order, so nothing should ever drift. One that did is a fault somewhere, so it is
  said aloud.

  It holds the days while it counts, the latest first as whoever moves them does, so an order that comes meanwhile waits and is
  added after. A day nobody moved yet is written empty first: there is a row to hold then, and it goes again at the end.

  ## Telemetry

    * `[:mishka_cms, :commerce_numbers, :rebuild]` for each store: `%{days: n, drifted: n}`, `%{site_id:}`;
    * `[:mishka_cms, :commerce_numbers, :drift]` for each day and currency that was wrong: `%{days: 1}`,
      `%{site_id:, day:, currency:, fields: [atom]}`. No amount is in it.
  """

  import Ecto.Query, only: [exclude: 2, from: 2]

  require Ash.Query

  alias AshPostgres.DataLayer.Info
  alias MishkaCommerce.{Amount, Failure}
  alias MishkaCommerce.Helpers.Days
  alias MishkaCommerce.Numbers.{DayTotal, HourTotal}
  alias MishkaCommerce.Orders.{Order, OrderEvent}
  alias MishkaCommerce.Store.StoreProfile

  @every_store %{shared: %{private: %{multitenancy: :bypass_all}}}
  @rebuilt [:mishka_cms, :commerce_numbers, :rebuild]
  @drift [:mishka_cms, :commerce_numbers, :drift]

  defmacrop hour(at, zone) do
    quote do
      fragment(
        "date_trunc('hour', ? AT TIME ZONE 'UTC' AT TIME ZONE ?)",
        unquote(at),
        unquote(zone)
      )
    end
  end

  @doc "Counts yesterday and today of every store again. A store that fails is logged, and the others go on."
  @spec nightly() :: :ok
  def nightly do
    StoreProfile
    |> Ash.Query.set_context(@every_store)
    |> Ash.Query.select([:site_id, :time_zone])
    |> Ash.stream!(authorize?: false, batch_size: 200)
    |> Enum.each(fn %{site_id: site_id, time_zone: zone} ->
      today = Days.day(DateTime.utc_now(), zone)

      try do
        rebuild(site_id, Date.add(today, -1), today)
      catch
        kind, reason ->
          Failure.log("Counting the days of a store again", kind, reason, __STACKTRACE__)
      end
    end)
  end

  @doc "Counts the days `from` to `to` of a store again, in one transaction, and answers how many of its rows were wrong."
  @spec rebuild(String.t(), Date.t(), Date.t()) :: non_neg_integer()
  def rebuild(site_id, %Date{} = from, %Date{} = to) do
    {:ok, drifted} = Ash.transact(DayTotal, fn -> counted_again(site_id, from, to) end)

    for {[day], currency, fields} <- drifted do
      about = %{site_id: site_id, day: day, currency: currency, fields: fields}
      :telemetry.execute(@drift, %{days: 1}, about)
    end

    counted = %{days: Date.diff(to, from) + 1, drifted: length(drifted)}
    :telemetry.execute(@rebuilt, counted, %{site_id: site_id})
    length(drifted)
  end

  defp counted_again(site_id, from, to) do
    %{time_zone: zone, currency: currency} =
      MishkaCommerce.public_store_profile!(tenant: site_id, authorize?: false)

    held = held(site_id, from, to, currency)
    since = Days.begins(from, zone)
    till = Days.over(to, zone)
    hours = hours(site_id, since, till, zone)

    days =
      Enum.group_by(
        hours,
        fn {{[day, _clock], currency}, _adds} -> {[day], currency} end,
        &elem(&1, 1)
      )

    drifted = written(DayTotal, held, summed(days), site_id)

    HourTotal
    |> Ash.Query.filter(day >= ^from and day <= ^to)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> then(&written(HourTotal, &1, hours, site_id))

    drifted
  end

  defp held(site_id, from, to, currency) do
    for day <- Enum.sort(Date.range(from, to), {:desc, Date}),
        do: write(DayTotal, {[day], currency}, %{}, site_id, :system_add)

    DayTotal
    |> Ash.Query.filter(day >= ^from and day <= ^to)
    |> Ash.Query.sort(day: :desc, currency: :asc)
    |> Ash.Query.lock(:for_update)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp hours(site_id, since, till, zone) do
    [
      placed(site_id, since, till, zone),
      sold(site_id, since, till, zone),
      moved(site_id, since, till, zone)
    ]
    |> Enum.concat()
    |> Enum.group_by(
      &{[NaiveDateTime.to_date(&1.hour), &1.hour.hour], &1.currency},
      &Map.drop(&1, [:hour, :currency])
    )
    |> summed()
  end

  defp summed(groups) do
    Map.new(groups, fn {key, parts} ->
      {key, Enum.reduce(parts, %{}, &more/2)}
    end)
  end

  defp more(adds, sum) do
    Map.merge(sum, adds, fn
      _name, %Money{} = one, other -> Money.add!(one, other)
      _name, one, other -> one + other
    end)
  end

  defp placed(site_id, since, till, zone) do
    orders =
      Order
      |> Ash.Query.filter(placed_at >= ^since and placed_at < ^till and not test)
      |> rows(site_id)

    from(order in orders,
      group_by: [selected_as(:hour), selected_as(:currency)],
      select: %{
        hour: selected_as(hour(order.placed_at, ^zone), :hour),
        currency: selected_as(fragment("(?).currency_code", order.total), :currency),
        placed: count()
      }
    )
    |> all(Order)
  end

  defp sold(site_id, since, till, zone) do
    orders =
      Order
      |> Ash.Query.filter(sold_at >= ^since and sold_at < ^till and not test)
      |> Ash.Query.filter(payment_state != :refunded and state != :ended)
      |> rows(site_id)

    from(order in orders,
      group_by: [selected_as(:hour), selected_as(:currency)],
      select: %{
        hour: selected_as(hour(order.sold_at, ^zone), :hour),
        currency: selected_as(fragment("(?).currency_code", order.total), :currency),
        orders: count(),
        units: type(sum(order.units), :integer),
        total: sum(fragment("(?).amount", order.total)),
        items: sum(fragment("(?).amount", order.items)),
        discount: sum(fragment("(?).amount", order.discount)),
        delivery_price: sum(fragment("(?).amount", order.delivery_price)),
        tax_total: sum(fragment("(?).amount", order.tax_total))
      }
    )
    |> all(Order)
  end

  defp moved(site_id, since, till, zone) do
    events =
      OrderEvent
      |> Ash.Query.filter(kind == :money and at >= ^since and at < ^till and not test)
      |> rows(site_id)

    from(event in events,
      group_by: [selected_as(:hour), selected_as(:currency)],
      select: %{
        hour: selected_as(hour(event.at, ^zone), :hour),
        currency: selected_as(fragment("(? -> 'sales') ->> 'currency'", event.facts), :currency),
        sales: sum(fragment("((? -> 'sales') ->> 'amount')::numeric", event.facts)),
        refunds: sum(fragment("((? -> 'back') ->> 'amount')::numeric", event.facts))
      }
    )
    |> all(OrderEvent)
  end

  defp rows(query, site_id) do
    {:ok, rows} =
      query
      |> Ash.Query.filter(site_id == ^site_id)
      |> Ash.Query.set_tenant(site_id)
      |> Ash.Query.data_layer_query()

    exclude(rows, :select)
  end

  defp all(query, resource) do
    for %{currency: "" <> currency} = row <- Info.repo(resource, :read).all(query) do
      Map.new(row, fn
        {name, %Decimal{} = sum} -> {name, Amount.of(currency, sum)}
        other -> other
      end)
    end
  end

  defp written(resource, rows, counted, site_id) do
    were =
      Map.new(
        rows,
        &{{Enum.map(resource.at(), fn at -> Map.fetch!(&1, at) end), &1.currency}, &1}
      )

    for {key, adds} <- counted, not is_map_key(were, key), something?(adds) do
      write(resource, key, adds, site_id)
      drift(key, resource.adds())
    end ++
      Enum.flat_map(were, fn {key, row} ->
        put_right(row, key, Map.get(counted, key, %{}), site_id)
      end)
  end

  defp put_right(%resource{} = row, {_at, currency} = key, adds, site_id) do
    adds = Map.merge(nothing(resource, currency), adds)
    wrong = Enum.reject(resource.adds(), &same?(Map.fetch!(row, &1), Map.fetch!(adds, &1)))

    cond do
      not something?(adds) -> Ash.destroy!(row, action: :system_forget, authorize?: false)
      wrong != [] -> write(resource, key, adds, site_id)
      true -> :ok
    end

    if wrong == [], do: [], else: [drift(key, wrong)]
  end

  defp drift({at, currency}, fields), do: {at, currency, fields}

  defp write(resource, {at, currency}, adds, site_id, action \\ :system_write) do
    row = resource.at() |> Enum.zip(at) |> Map.new() |> Map.put(:currency, currency)
    adds = Map.take(Map.merge(nothing(resource, currency), adds), resource.adds())

    resource
    |> Ash.Changeset.for_create(action, Map.merge(row, adds), tenant: site_id, authorize?: false)
    |> Ash.create!()
  end

  defp nothing(resource, currency) do
    Map.new(resource.adds(), fn name ->
      if Ash.Resource.Info.attribute(resource, name).type == Amount,
        do: {name, Amount.of(currency, 0)},
        else: {name, 0}
    end)
  end

  defp something?(adds), do: Enum.any?(adds, fn {_name, value} -> not nothing?(value) end)

  defp nothing?(%Money{} = amount), do: Money.zero?(amount)
  defp nothing?(number), do: number == 0

  defp same?(%Money{} = one, other), do: Amount.same?(one, other)
  defp same?(one, other), do: one == other
end
