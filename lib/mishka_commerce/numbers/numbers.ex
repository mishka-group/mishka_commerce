# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers do
  @moduledoc """
  Every number a page, a card, the bell or a report shows, worked out in one place, so it is the same on each of them.

  ## What the words mean

    * **Sales** are what buyers paid, with delivery and tax and after the discount, less what went back to them. Each counts on
      the day it moved: a refund makes the sales of its own day less, not those of the day of the order.
    * **Orders** are those the store sold: it had money of them and did not give all of it back. They count on the day the money
      came. **Orders placed** are all of the day, those that wait for their money too.
    * **An average order** is what the orders sold came to, over how many they are (`average/1`).
    * A test order is in no number.
    * A day is a day of the store, by its own clock (`MishkaCommerce.Helpers.TimeZones`).
    * Two currencies are never added up: a number of money is a list, an amount for each currency, the store's own first, and on All
      stores the one with the most orders.

  They come from `MishkaCommerce.Numbers.DayTotal` and `MishkaCommerce.Numbers.HourTotal`, which move in the transaction of the
  order. What only the orders know, such as where the parcels go, is grouped over the orders sold in the same days.

  ## Who asks

  The first argument is a person: theirs is their store, and a master's on All stores is every one. A number is read under the
  policies of the rows it is made of, so who may not read the orders gets no sum of them. Each function is one grouped read, beside
  the one of the stores, however many orders there are.
  """

  import Ash.Expr
  import Ecto.Query, only: [from: 2]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.Numbers.{DayTotal, HourTotal, Span}
  alias MishkaCommerce.Numbers.Helpers.Scope
  alias MishkaCommerce.Orders.{Order, OrderLine}

  @counts [:placed, :orders, :units]
  @weeks 4

  @typedoc "The totals of some days in one currency: what `MishkaCommerce.Numbers.DayTotal` counts, each added up."
  @type totals :: map()

  @doc "The totals of today, one for each currency the stores sell in, a day with nothing too."
  @spec today(map()) :: [totals()]
  def today(user) do
    stores = Scope.stores(user)
    DayTotal |> days(user, Scope.on(stores)) |> by_currency(stores)
  end

  @doc """
  The days of a span (`MishkaCommerce.Numbers.Span`), and of the one before it: the `totals` and the totals that `were`, for each
  currency, and for a chart the `points` and those `before`, under each currency.
  """
  @spec span(map(), String.t() | nil) :: %{
          span: Span.t(),
          totals: [totals()],
          were: [totals()],
          points: %{String.t() => [totals()]},
          before: %{String.t() => [totals()]}
        }
  def span(user, name) do
    stores = Scope.stores(user)
    span = Span.of(name, Scope.today(stores))
    rows = days(DayTotal, user, expr(day >= ^span.was_from and day <= ^span.till))
    {now, all} = Enum.split_with(rows, &(not Date.before?(&1.day, span.from)))
    were = Enum.reject(all, &Date.after?(&1.day, span.was_till))
    totals = by_currency(now, stores)
    currencies = Enum.map(totals, & &1.currency)

    %{
      span: span,
      totals: totals,
      were: Enum.map(currencies, &added_up(were, &1)),
      points: points(span, span.from, now, currencies),
      before: points(span, span.was_from, were, currencies)
    }
  end

  defp points(span, from, rows, currencies) do
    slots = Enum.group_by(rows, &{&1.currency, Span.slot(span, from, &1.day)})
    starts = span |> Span.starts() |> Enum.with_index()

    Map.new(currencies, fn currency ->
      points =
        for {day, slot} <- starts,
            do: slots |> Map.get({currency, slot}, []) |> added_up(currency) |> Map.put(:day, day)

      {currency, points}
    end)
  end

  @doc """
  Today hour by hour, and the same day a week ago, in the first currency: 24 of each, with how many orders came and the sales.
  `clock` is the hour it is now in the store, and `week_ago` the sales of that day until the same hour.
  """
  @spec hours(map()) :: map()
  def hours(user) do
    stores = Scope.stores(user)
    today = Scope.today(stores)
    either = expr(^Scope.on(stores) or ^Scope.on(stores, 7))

    rows =
      from(hour in Scope.query(HourTotal, user, either),
        group_by: [hour.day, hour.clock, fragment("(?).currency_code", hour.sales)],
        select: %{
          day: hour.day,
          clock: hour.clock,
          currency: fragment("(?).currency_code", hour.sales),
          placed: type(sum(hour.placed), :integer),
          orders: type(sum(hour.orders), :integer),
          sales: sum(fragment("(?).amount", hour.sales))
        }
      )
      |> Scope.all(HourTotal)
      |> Enum.map(&money(&1, [:sales]))

    currency = rows |> currencies(stores) |> List.first("USD")

    {now, ago} =
      rows
      |> Enum.filter(&(&1.currency == currency))
      |> Enum.split_with(&(Date.diff(today, &1.day) <= 1))

    clock = clock(stores)
    before = by_clock(ago, currency)

    %{
      currency: currency,
      clock: clock,
      now: by_clock(now, currency),
      before: before,
      week_ago: before |> Enum.take(clock + 1) |> Enum.map(& &1.sales) |> Amount.total(currency)
    }
  end

  defp clock([%{time_zone: zone}]), do: DateTime.now!(zone).hour
  defp clock(_many), do: DateTime.utc_now().hour

  defp by_clock(rows, currency) do
    clocks = Enum.group_by(rows, & &1.clock)

    for clock <- 0..23 do
      rows = Map.get(clocks, clock, [])

      %{
        clock: clock,
        placed: Enum.sum_by(rows, & &1.placed),
        orders: Enum.sum_by(rows, & &1.orders),
        sales: rows |> Enum.map(& &1.sales) |> Amount.total(currency)
      }
    end
  end

  @doc "How many orders came at each hour of the week in the last four weeks: `{weekday, clock}`, from Monday, 1."
  @spec week(map()) :: %{{1..7, 0..23} => pos_integer()}
  def week(user) do
    today = user |> Scope.stores() |> Scope.today()
    since = Date.add(today, 1 - @weeks * 7)

    from(hour in Scope.query(HourTotal, user, expr(day >= ^since and placed > 0)),
      group_by: [fragment("extract(isodow from ?)", hour.day), hour.clock],
      select: {
        {type(fragment("extract(isodow from ?)", hour.day), :integer), hour.clock},
        type(sum(hour.placed), :integer)
      }
    )
    |> Scope.all(HourTotal)
    |> Map.new()
  end

  @doc """
  What this month sold of what the store hopes for: nil on All stores and while it hopes for nothing. `pace` is what the month comes
  to if it goes on as it did, and `share` how much of the goal there is, in percent.
  """
  @spec goal(map()) :: map() | nil
  def goal(%{site_id: nil}), do: nil

  def goal(user) do
    [%{goal: goal, currency: currency}] = stores = Scope.stores(user)
    today = Scope.today(stores)
    from = Date.beginning_of_month(today)

    if goal && Money.positive?(goal) do
      rows = days(DayTotal, user, expr(day >= ^from and day <= ^today))
      %{sales: sales} = added_up(rows, currency)

      pace =
        sales |> Money.mult!(Date.days_in_month(today)) |> Money.div!(today.day) |> Amount.round()

      %{
        goal: goal,
        sales: sales,
        month: from,
        pace: pace,
        share: percent(sales, goal),
        paced: percent(pace, goal)
      }
    end
  end

  @doc "How the orders sold in the span were paid: how many by each way to pay, and what they came to, the most used first."
  @spec ways(map(), String.t() | nil) :: [map()]
  def ways(user, name) do
    from(order in sold(user, name),
      group_by: [order.payment_way, fragment("(?).currency_code", order.total)],
      order_by: [desc: count(), asc: order.payment_way],
      select: %{
        way: order.payment_way,
        currency: fragment("(?).currency_code", order.total),
        orders: count(),
        total: sum(fragment("(?).amount", order.total))
      }
    )
    |> Scope.all(Order)
    |> Enum.map(&money(&1, [:total]))
    |> Enum.group_by(& &1.way)
    |> Enum.map(fn {way, rows} ->
      %{way: way, orders: Enum.sum_by(rows, & &1.orders), totals: Enum.map(rows, & &1.total)}
    end)
    |> Enum.sort_by(&{-&1.orders, &1.way || ""})
  end

  @doc """
  Where the orders sold in the span went: the countries with the most, at most `limit`, `nil` for those with no address, picked up
  or sent as a file. `all` are all the orders and `places` all the countries.
  """
  @spec places(map(), String.t() | nil, pos_integer()) :: %{
          rows: [map()],
          all: non_neg_integer(),
          places: non_neg_integer()
        }
  def places(user, name, limit \\ 5) do
    rows =
      from(order in sold(user, name),
        group_by: fragment("? ->> 'country'", order.ship_to),
        order_by: [desc: count()],
        limit: ^limit,
        select: %{
          country: fragment("? ->> 'country'", order.ship_to),
          orders: count(),
          all: type(fragment("sum(count(*)) OVER ()"), :integer),
          places: fragment("count(*) OVER ()")
        }
      )
      |> Scope.all(Order)

    %{
      rows: Enum.map(rows, &Map.take(&1, [:country, :orders])),
      all: rows |> List.first(%{all: 0}) |> Map.fetch!(:all),
      places: rows |> List.first(%{places: 0}) |> Map.fetch!(:places)
    }
  end

  @doc "What sold best in the span: the products with the most units, at most `limit`, each with its orders and its sales."
  @spec products(map(), String.t() | nil, pos_integer()) :: [map()]
  def products(user, name, limit \\ 5) do
    stores = Scope.stores(user)
    span = Span.of(name, Scope.today(stores))

    sold =
      expr(
        not is_nil(product_id) and ^Scope.since(stores, :placed_at, span.from) and
          not order.test and order.state != :ended and order.payment_state != :refunded and
          not is_nil(order.sold_at)
      )

    from(line in Scope.query(OrderLine, user, sold),
      group_by: [line.product_id, fragment("(?).currency_code", line.total)],
      order_by: [desc: sum(line.quantity), asc: line.product_id],
      limit: ^limit,
      select: %{
        id: type(line.product_id, :string),
        name: fragment("(array_agg(? ORDER BY ? DESC))[1]", line.name, line.placed_at),
        look: fragment("(array_agg(? ORDER BY ? DESC))[1]", line.look, line.placed_at),
        currency: fragment("(?).currency_code", line.total),
        units: type(sum(line.quantity), :integer),
        orders: count(line.order_id, :distinct),
        sales: sum(fragment("(?).amount", line.total))
      }
    )
    |> Scope.all(OrderLine)
    |> Enum.map(&money(&1, [:sales]))
  end

  @doc """
  Who bought in the span: how many `buyers`, how many of them `again`, having bought before, how many customers there are in `all`,
  how many of them are `new`, and the `best`, at most `limit`, by what they spent.
  """
  @spec buyers(map(), String.t() | nil, pos_integer()) :: map()
  def buyers(user, name, limit \\ 3) do
    stores = Scope.stores(user)
    span = Span.of(name, Scope.today(stores))
    named = sold(user, name) |> known()

    counted =
      from(order in named,
        select: %{
          buyers: count(order.customer_id, :distinct),
          again:
            fragment(
              "count(DISTINCT ?) FILTER (WHERE EXISTS (SELECT 1 FROM mishka_commerce_orders AS earlier WHERE earlier.customer_id = ? AND earlier.placed_at < ? AND NOT earlier.test AND earlier.sold_at IS NOT NULL))",
              order.customer_id,
              order.customer_id,
              order.placed_at
            )
        }
      )

    [%{buyers: buyers, again: again}] = Scope.all(counted, Order)

    customers =
      from(customer in Scope.query(Customer, user, expr(is_nil(erased_at))),
        select: %{
          all: count(),
          new: filter(count(), customer.inserted_at >= ^midnight(span.from))
        }
      )

    [%{all: all, new: new}] = Scope.all(customers, Customer)

    %{buyers: buyers, again: again, all: all, new: new, best: best(named, limit)}
  end

  defp best(named, limit) do
    from(order in named,
      group_by: [order.customer_id, fragment("(?).currency_code", order.total)],
      order_by: [desc: sum(fragment("(?).amount", order.total)), asc: order.customer_id],
      limit: ^limit,
      select: %{
        id: type(order.customer_id, :string),
        name: max(order.customer_name),
        email: type(max(fragment("?::text", order.email)), :string),
        currency: fragment("(?).currency_code", order.total),
        orders: count(),
        spent: sum(fragment("(?).amount", order.total))
      }
    )
    |> Scope.all(Order)
    |> Enum.map(&money(&1, [:spent]))
  end

  defp known(orders), do: from(order in orders, where: not is_nil(order.customer_id))

  defp midnight(day), do: DateTime.new!(day, ~T[00:00:00.000000])

  @doc """
  The stores of a master on All stores, those with the most orders of the span first, at most `limit`, each with its totals in every
  currency. Nothing for a person of one store.
  """
  @spec stores(map(), String.t() | nil, pos_integer()) :: [
          %{site_id: String.t(), totals: [totals()]}
        ]
  def stores(user, name, limit \\ 6)
  def stores(%{site_id: "" <> _one}, _name, _limit), do: []

  def stores(master, name, limit) do
    stores = Scope.stores(master)
    span = Span.of(name, Scope.today(stores))
    days = Scope.query(DayTotal, master, expr(day >= ^span.from and day <= ^span.till))

    from(day in days,
      group_by: [day.site_id, day.currency],
      order_by: [desc: sum(day.orders), asc: day.site_id],
      limit: ^limit,
      select: %{
        site_id: type(day.site_id, :string),
        currency: day.currency,
        orders: type(sum(day.orders), :integer),
        units: type(sum(day.units), :integer),
        sales: sum(fragment("(?).amount", day.sales))
      }
    )
    |> Scope.all(DayTotal)
    |> Enum.map(&money(&1, [:sales]))
    |> Enum.chunk_by(& &1.site_id)
    |> Enum.map(fn [%{site_id: site_id} | _more] = totals ->
      %{site_id: site_id, totals: totals}
    end)
  end

  @doc "One number of money out of `totals`, for each currency: those that are something, or that of the first when none is."
  @spec amounts([totals()], atom()) :: [Money.t()]
  def amounts([first | _others] = totals, name) do
    case totals |> Enum.map(&Map.fetch!(&1, name)) |> Enum.reject(&Money.zero?/1) do
      [] -> [Map.fetch!(first, name)]
      some -> some
    end
  end

  def amounts([], _name), do: []

  @doc "What an order came to usually, nil while none is sold."
  @spec average(totals()) :: Money.t() | nil
  def average(%{orders: orders, total: total}) when orders > 0,
    do: total |> Money.div!(orders) |> Amount.round()

  def average(_none), do: nil

  @doc "By how many percent `now` is more, or less, than `before`. nil while there was nothing before."
  @spec change(Money.t() | number(), Money.t() | number()) :: integer() | nil
  def change(%Money{} = now, %Money{} = before), do: change(now.amount, before.amount)

  def change(now, before) do
    if Decimal.gt?(before, 0),
      do: now |> Decimal.sub(before) |> of_hundred(before)
  end

  @doc "How much of `all` there is, in whole percent."
  @spec percent(Money.t() | number(), Money.t() | number()) :: integer()
  def percent(%Money{} = some, %Money{} = all), do: percent(some.amount, all.amount)

  def percent(some, all),
    do: if(Decimal.gt?(all, 0), do: of_hundred(some, all), else: 0)

  defp of_hundred(some, all),
    do: some |> Decimal.mult(100) |> Decimal.div(all) |> Decimal.round() |> Decimal.to_integer()

  defp sold(user, name) do
    stores = Scope.stores(user)
    span = Span.of(name, Scope.today(stores))

    Scope.query(
      Order,
      user,
      expr(
        ^Scope.since(stores, :sold_at, span.from) and not test and state != :ended and
          payment_state != :refunded
      )
    )
  end

  defp days(resource, user, filter) do
    from(day in Scope.query(resource, user, filter),
      group_by: [day.day, day.currency],
      select: %{
        day: day.day,
        currency: day.currency,
        placed: type(sum(day.placed), :integer),
        orders: type(sum(day.orders), :integer),
        units: type(sum(day.units), :integer),
        sales: sum(fragment("(?).amount", day.sales)),
        refunds: sum(fragment("(?).amount", day.refunds)),
        total: sum(fragment("(?).amount", day.total)),
        items: sum(fragment("(?).amount", day.items)),
        discount: sum(fragment("(?).amount", day.discount)),
        delivery_price: sum(fragment("(?).amount", day.delivery_price)),
        tax_total: sum(fragment("(?).amount", day.tax_total))
      }
    )
    |> Scope.all(resource)
    |> Enum.map(&money(&1, DayTotal.adds() -- @counts))
  end

  defp money(%{currency: currency} = row, names),
    do: Enum.reduce(names, row, &Map.update!(&2, &1, fn sum -> Amount.of(currency, sum) end))

  defp by_currency(rows, stores), do: rows |> currencies(stores) |> Enum.map(&added_up(rows, &1))

  defp currencies(rows, stores) do
    own = stores |> Enum.map(& &1.currency) |> Enum.uniq()
    orders = Enum.group_by(rows, & &1.currency, & &1.orders)

    case own do
      [only] -> [only | orders |> Map.keys() |> Enum.sort() |> List.delete(only)]
      many -> (many ++ Map.keys(orders)) |> Enum.uniq() |> Enum.sort_by(&most(&1, orders))
    end
  end

  defp most(currency, orders), do: {-Enum.sum(Map.get(orders, currency, [])), currency}

  defp added_up(rows, currency) do
    rows
    |> Enum.filter(&(&1.currency == currency))
    |> Enum.reduce(nothing(currency), fn row, sum ->
      Enum.reduce(DayTotal.adds(), sum, fn name, sum ->
        Map.update!(sum, name, &plus(&1, Map.fetch!(row, name)))
      end)
    end)
  end

  defp nothing(currency) do
    DayTotal.adds()
    |> Map.new(&{&1, if(&1 in @counts, do: 0, else: Amount.of(currency, 0))})
    |> Map.put(:currency, currency)
  end

  defp plus(%Money{} = one, other), do: Money.add!(one, other)
  defp plus(one, other), do: one + other
end
