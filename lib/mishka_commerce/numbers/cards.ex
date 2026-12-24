# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Cards do
  @moduledoc """
  What the cards of the Overview read that is no total of the days (`MishkaCommerce.Numbers`): where the orders stand, the ones
  that came last, what runs out, the codes, the words buyers searched, and what a new store does first.

  Each is asked as the person who looks and costs a fixed number of reads, however many orders the store has.
  """

  import Ash.Expr
  import Ecto.Query, only: [from: 2]

  require Ash.Query

  alias MishkaCommerce.{Amount, Delivery, Pay}
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Numbers.Helpers.Scope
  alias MishkaCommerce.Numbers.Span
  alias MishkaCommerce.Offers.{Discount, DiscountUse}
  alias MishkaCommerce.Orders.{Order, OrderList}
  alias MishkaCommerce.Stock.Shelf
  alias MishkaCommerce.Storefront.{SearchTerm, VisitDay}

  @days 30
  @unnumbered 1000

  @doc """
  How many orders wait at each stage, by the tabs of the orders list: `to_ship`, `packed`, `on_its_way`, and `delivered` in the
  last 30 days. `on_hold` are those that stand still, and `oldest` is when the one that waits longest to be packed was sold.
  """
  @spec stages(map()) :: map()
  def stages(user) do
    asked =
      for lane <- ~w(to_ship on_hold packed on_its_way)a,
          do: {lane, :count, query: [filter: expr(^under(lane) and not test)]}

    late = [filter: expr(^under(:to_ship) and not test), sort: [sold_at: :asc]]

    delivered = expr(^under(:delivered) and not test and done_at >= ago(^@days, :day))

    more = [
      {:oldest, :first, field: :sold_at, query: late},
      {:delivered, :count, query: [filter: delivered]}
    ]

    user |> orders() |> Ash.aggregate!(asked ++ more, Reader.opts(user))
  end

  defp under(lane), do: lane |> to_string() |> OrderList.under()

  defp orders(%{site_id: site_id} = user),
    do:
      Ash.Query.for_read(
        Order,
        Reader.action(site_id, :read, :master_read),
        %{},
        Reader.opts(user)
      )

  @doc "The orders that came last, at most `limit`, without the tests, with what was bought."
  @spec latest(map(), pos_integer()) :: [Order.t()]
  def latest(user, limit \\ 6) do
    user
    |> orders()
    |> Ash.Query.filter(not test)
    |> Ash.Query.sort(placed_at: :desc)
    |> Ash.Query.limit(limit)
    |> Ash.Query.load(:lines)
    |> Ash.read!(page: false)
  end

  @doc "The variants on sale that are sold out or low, what is gone first, at most `limit`, and how many there are."
  @spec short(map(), pos_integer()) :: %{rows: [Shelf.t()], count: non_neg_integer()}
  def short(%{site_id: site_id} = user, limit \\ 6) do
    %{results: rows, count: count} =
      Shelf
      |> Ash.Query.for_read(Reader.action(site_id, :list, :master_list), %{}, Reader.opts(user))
      |> Ash.Query.filter(live and state in [:sold_out, :low])
      |> Ash.Query.sort(need: :asc, to_sell: :asc, id: :asc)
      |> Ash.Query.load([:look, :name, :to_sell, :state, :lasts, :coming])
      |> Ash.read!(page: [limit: limit, count: true])

    %{rows: rows, count: count}
  end

  @doc """
  What the discounts gave away in the span: the `rows` with the most uses, at most `limit`, each in one currency, how many orders
  had one in `orders`, and `given` in each currency.
  """
  @spec codes(map(), String.t() | nil, pos_integer()) :: map()
  def codes(user, name, limit \\ 3) do
    %{from: from} = name |> Span.of(user |> Scope.stores() |> Scope.today())
    uses = Scope.query(DiscountUse, user, expr(is_nil(returned_at) and day >= ^from))

    given =
      from(use in uses,
        group_by: use.currency,
        select: %{
          currency: use.currency,
          orders: count(use.order_id, :distinct),
          given: sum(fragment("(?).amount", use.amount))
        }
      )
      |> Scope.all(DiscountUse)

    %{
      rows: uses |> most_used(limit) |> named(user),
      orders: Enum.sum_by(given, & &1.orders),
      given: Enum.map(given, &Amount.of(&1.currency, &1.given))
    }
  end

  defp most_used(uses, limit) do
    from(use in uses,
      group_by: [use.discount_id, use.currency],
      order_by: [desc: count(), asc: use.discount_id],
      limit: ^limit,
      select: %{
        id: type(use.discount_id, :string),
        currency: use.currency,
        uses: count(),
        given: sum(fragment("(?).amount", use.amount)),
        sales: sum(fragment("(?).amount", use.sales))
      }
    )
    |> Scope.all(DiscountUse)
  end

  defp named([], _user), do: []

  defp named(rows, %{site_id: site_id} = user) do
    ids = Enum.map(rows, & &1.id)

    names =
      Discount
      |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(user))
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.load(:code)
      |> Ash.read!(page: false)
      |> Map.new(&{&1.id, &1.code || &1.name})

    for row <- rows do
      %{
        row
        | given: Amount.of(row.currency, row.given),
          sales: Amount.of(row.currency, row.sales)
      }
      |> Map.put(:name, names[row.id])
    end
  end

  @doc "The words searched most in the last 30 days, at most `limit`: how often, and how often something was found."
  @spec searches(map(), pos_integer()) :: [map()]
  def searches(user, limit \\ 5) do
    from(term in Scope.query(SearchTerm, user, expr(day >= ago(^@days, :day))),
      group_by: term.term,
      order_by: [desc: sum(term.count), asc: term.term],
      limit: ^limit,
      select: %{
        term: term.term,
        count: type(sum(term.count), :integer),
        found: type(sum(term.found), :integer)
      }
    )
    |> Scope.all(SearchTerm)
  end

  @doc "How many pages of the shop were seen in the last 30 days."
  @spec seen(map()) :: non_neg_integer()
  def seen(user) do
    [seen] =
      from(day in Scope.query(VisitDay, user, expr(day >= ago(^@days, :day))),
        select: type(coalesce(sum(day.count), 0), :integer)
      )
      |> Scope.all(VisitDay)

    seen
  end

  @doc """
  What a store that no order came to yet has to do before the first one, `{step, done?}` in their order, or nil once one came and on
  All stores.
  """
  @spec first_steps(map()) :: [{atom(), boolean()}] | nil
  def first_steps(%{site_id: nil}), do: nil

  def first_steps(%{site_id: site_id} = user) do
    case Scope.stores(user) do
      [%{last_order_number: @unnumbered} = store] ->
        [
          products: product?(site_id),
          delivery: Delivery.ready(site_id) == :ok,
          payments: Pay.ways(site_id) != [],
          open: store.state == :open
        ]

      _sold_already ->
        nil
    end
  end

  defp product?(site_id) do
    Product
    |> Ash.Query.filter(status == :live)
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end
end
