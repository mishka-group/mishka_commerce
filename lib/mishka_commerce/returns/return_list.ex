# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.ReturnList do
  @moduledoc """
  What the tabs and the filters of the page Returns mean, for its table and its counts alike, so a tab says the number of the rows it
  shows. The numbers over the list are of the last 30 days.

  | Tab | Returns |
  |---|---|
  | `asked` | wait for an answer, the oldest first |
  | `on_way` | approved, and not back yet |
  | `came` | back, and the buyer waits for the money or another one |
  | `closed` | settled or declined |

  The share of the orders is told to who only answers returns too: how many orders there are says no more than a number.

  A return of a test order is in the lists, under its mark, and in no number of the 30 days.
  """

  import Ash.Expr

  require Ash.Query

  alias Ash.Query
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Helpers
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Orders.{Counts, Order}
  alias MishkaCommerce.Returns.{CreditNote, Return}

  @lanes ~w(asked on_way came closed)
  @names Map.new(["all" | @lanes], &{&1, String.to_atom(&1)})
  @days 30
  @most 20
  @slots Enum.map(1..@most, &:"part_#{&1}")

  @doc "The tabs, in the order they are drawn."
  @spec lanes() :: [String.t()]
  def lanes, do: @lanes

  @doc "The query narrowed by one filter. A value it does not know changes nothing."
  @spec narrow(Query.t(), atom(), term()) :: Query.t()
  def narrow(query, :lane, "asked"),
    do: query |> Query.filter(state == :asked) |> Query.unset(:sort) |> Query.sort(:asked_at)

  def narrow(query, :lane, lane) when lane in @lanes, do: Query.filter(query, ^under(lane))
  def narrow(query, :reason, "" <> key) when key != "", do: Query.filter(query, reason == ^key)

  def narrow(query, :wants, wants) when wants in ["money", "another", "credit"],
    do: Query.filter(query, wants == ^wants)

  def narrow(query, :q, "" <> text) do
    case text |> String.trim() |> String.trim_leading("#") |> String.slice(0, 200) do
      "" -> query
      text -> Query.filter(query, found_by(text: ^Helpers.sought(text)))
    end
  end

  def narrow(query, _filter, _unknown), do: query

  defp under("all"), do: expr(true)
  defp under("asked"), do: expr(state == :asked)
  defp under("on_way"), do: expr(state == :approved)
  defp under("came"), do: expr(state in [:received, :settling])
  defp under("closed"), do: expr(state in [:settled, :declined])

  @doc "How many returns `user` may read are under each tab, and since when the oldest one waits for an answer, under `oldest`."
  @spec counts(map()) :: %{String.t() => non_neg_integer() | DateTime.t() | nil}
  def counts(user) do
    oldest =
      {:oldest, :min, field: :asked_at, query: [filter: expr(^under("asked") and not test)]}

    asked = for {lane, name} <- @names, do: {name, :count, query: [filter: under(lane)]}
    counted = Return |> read(user) |> Ash.aggregate!([oldest | asked], Reader.opts(user))
    Map.new(counted, fn {name, number} -> {to_string(name), number} end)
  end

  @doc "How many real returns wait for an answer, and how many are back and wait for the money or another one."
  @spec waiting(map()) :: %{asked: non_neg_integer(), came: non_neg_integer()}
  def waiting(user) do
    asked =
      for {name, lane} <- [asked: "asked", came: "came"],
          do: {name, :count, query: [filter: expr(^under(lane) and not test)]}

    aggregated(Return, user, asked)
  end

  @doc """
  The last 30 days: how many came back and what share of the orders that is, what went back to buyers in each currency, and the reasons,
  the most given first, each with its share.
  """
  @spec lately(map()) :: %{
          count: non_neg_integer(),
          share: float() | nil,
          back: [Money.t()],
          reasons: [map()]
        }
  def lately(user) do
    recent = expr(not test and state != :declined and asked_at > ago(^@days, :day))
    reasons = reasons(user, recent)
    count = Enum.sum_by(reasons, & &1.count)

    %{
      count: count,
      share: share(count, orders(user)),
      back: back(user),
      reasons: Enum.map(reasons, &Map.put(&1, :share, share(&1.count, count)))
    }
  end

  defp share(_count, 0), do: nil
  defp share(count, all), do: min(count / all, 1.0)

  defp reasons(user, recent) do
    given =
      Return
      |> read(user)
      |> Query.filter(^recent)
      |> Query.distinct([:reason])
      |> Query.distinct_sort(reason: :asc, asked_at: :desc)
      |> Query.select([:reason, :reason_label, :faulty, :site_id])
      |> Query.limit(@most)
      |> Ash.read!()

    asked =
      for {%{reason: key}, slot} <- Enum.zip(given, @slots),
          do: {slot, :count, query: [filter: expr(^recent and reason == ^key)]}

    counted = if asked == [], do: %{}, else: aggregated(Return, user, asked)

    for {%{reason: key, reason_label: label, faulty: faulty?}, slot} <- Enum.zip(given, @slots) do
      %{key: key, label: label, faulty: faulty?, count: counted[slot]}
    end
    |> Enum.sort_by(&{-&1.count, &1.label})
  end

  defp orders(%{site_id: site_id} = user) do
    Order
    |> Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(user))
    |> Query.filter(not test and placed_at > ago(^@days, :day))
    |> Ash.count!(authorize?: false)
  end

  defp back(user) do
    currencies = user |> Counts.currencies() |> Enum.zip(@slots)

    asked =
      for {currency, slot} <- currencies do
        fits = expr(amount[:currency] == ^currency and inserted_at > ago(^@days, :day))
        {slot, :sum, field: :worth, query: [filter: fits]}
      end

    sums = if asked == [], do: %{}, else: aggregated(CreditNote, user, asked)

    for {currency, slot} <- currencies, amount = Amount.of(currency, sums[slot] || 0) do
      amount
    end
    |> Enum.filter(&Money.positive?/1)
  end

  defp aggregated(resource, user, asked),
    do: resource |> read(user) |> Ash.aggregate!(asked, Reader.opts(user))

  defp read(resource, %{site_id: site_id} = user) do
    Query.for_read(
      resource,
      Reader.action(site_id, :read, :master_read),
      %{},
      Reader.opts(user)
    )
  end
end
