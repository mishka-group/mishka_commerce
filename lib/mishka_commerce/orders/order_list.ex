# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.OrderList do
  @moduledoc """
  What the filters of the orders list mean, for the table of the page and for its counts alike, so a tab says the number of
  the rows it shows:

      Order |> OrderList.narrow(:lane, "to_ship") |> OrderList.narrow(:q, "10482")

  | Filter | Values |
  |---|---|
  | `:lane` | `to_ship`: its money lets it go on and it is not packed; `on_hold`; `packed`; `on_its_way`; `delivered`; `awaiting`: money is still to come; `refunded`: all or a part went back; `failed`: the payment failed or is disputed |
  | `:q` | words in the number, the name, the email, the city, or in the name or the SKU of a line. A leading `#` is dropped |
  | `:product` | the id of a product of a line |
  | `:way` | the key of a way to pay, `none` for an order that costs nothing |
  | `:period` | `today` or `week`: the last seven days, by the day of the order's own store |
  | `:mark` | `risk`: a payment to look at; `pickup`: the buyer picks it up; `test`: test orders; `step:<key>`: those that wait at a step of the flow, in one store |

  A test order is in no list but its own (`shown/2`). A cancelled order is under "All", and under "Refunded" when its money went back.
  """

  import Ash.Expr

  require Ash.Query

  alias Ash.Query
  alias MishkaCommerce.Orders.{FlowReport, Order}
  alias MishkaCommerce.Orders.Helpers.Days

  @lanes ~w(to_ship on_hold packed on_its_way delivered awaiting refunded failed)
  @marks ~w(risk pickup)
  @views ~w(all today to_ship_today on_hold_week cod_on_its_way)
  @names Map.new(@lanes ++ @marks ++ @views, &{&1, String.to_atom(&1)})

  @doc "The tabs, in the order they are drawn."
  @spec lanes() :: [String.t()]
  def lanes, do: @lanes

  @doc "What the orders under a tab have in common, `all` for every one."
  @spec under(String.t()) :: Ash.Expr.t()
  def under("all"), do: expr(true)
  def under(lane) when lane in @lanes, do: lane(lane)

  @doc "The query narrowed by one filter. A value it does not know changes nothing."
  @spec narrow(Query.t() | module(), atom(), term(), String.t() | nil) :: Query.t()
  def narrow(query, filter, value, site_id \\ nil) do
    case asked(filter, value, site_id) do
      nil -> Query.new(query)
      asked -> Query.filter(query, ^asked)
    end
  end

  @doc "The orders without the tests, or the tests alone when the filters ask for them."
  @spec shown(Query.t() | module(), map()) :: Query.t()
  def shown(query, %{mark: "test"}), do: Query.filter(query, test)
  def shown(query, _values), do: Query.filter(query, not test)

  @doc "The aggregates that count every tab, mark and tile, for `Ash.aggregate/3` over the store's orders."
  @spec counts(String.t() | nil) :: [tuple()]
  def counts(site_id) do
    lanes = for lane <- @lanes, do: count(lane, lane(lane))
    marks = for mark <- @marks, do: count(mark, mark(mark))
    today = period("today", site_id)
    week = period("week", site_id)

    views = [
      count("all", expr(true)),
      count("today", today),
      count("to_ship_today", expr(^lane("to_ship") and ^today)),
      count("on_hold_week", expr(^lane("on_hold") and ^week)),
      count("cod_on_its_way", expr(^lane("on_its_way") and ^way("offline:cash_on_delivery")))
    ]

    [{:tests, :count, query: [filter: expr(test)]} | lanes ++ marks ++ views]
  end

  @doc "The filter of the orders placed today, each by the day of its own store."
  @spec today(String.t() | nil) :: Ash.Expr.t()
  def today(site_id), do: period("today", site_id)

  defp count(name, asked),
    do: {Map.fetch!(@names, name), :count, query: [filter: expr(not test and ^asked)]}

  defp asked(:lane, lane, _site_id) when lane in @lanes, do: lane(lane)
  defp asked(:mark, mark, _site_id) when mark in @marks, do: mark(mark)

  defp asked(:mark, "step:" <> key, "" <> site_id) do
    keys = FlowReport.standing(key, site_id)
    expr(state in [:open, :on_hold] and payment_state != :refunded and step_key in ^keys)
  end

  defp asked(:way, "" <> way, _site_id) when way != "", do: way(way)

  defp asked(:period, period, site_id) when period in ["today", "week"],
    do: period(period, site_id)

  defp asked(:q, "" <> text, _site_id), do: found(text)

  defp asked(:product, id, _site_id) do
    case Ecto.UUID.cast(id) do
      {:ok, id} -> expr(exists(lines, product_id == ^id))
      :error -> nil
    end
  end

  defp asked(_filter, _unknown, _site_id), do: nil

  defp found(text) do
    case text |> String.trim() |> String.trim_leading("#") |> String.slice(0, 200) do
      "" -> nil
      text -> expr(found_by(text: ^text))
    end
  end

  defp lane("to_ship"),
    do: expr(state == :open and stage == :paid and payment_state != :refunded and cleared)

  defp lane("on_hold"), do: expr(state == :on_hold)

  defp lane("packed"),
    do: expr(state == :open and stage == :packed and payment_state != :refunded)

  defp lane("on_its_way"),
    do: expr(state == :open and stage in [:shipped, :delivered] and payment_state != :refunded)

  defp lane("delivered"), do: expr(state == :done)

  defp lane("awaiting"),
    do: expr(state in [:open, :on_hold] and payment_state in [:awaiting, :part_paid])

  defp lane("refunded"), do: expr(payment_state in [:refunded, :partly_refunded])
  defp lane("failed"), do: expr((payment_state == :failed and state != :ended) or disputed)

  defp mark("risk"),
    do: expr(risk in [:elevated, :highest] and is_nil(risk_answered_at) and state != :ended)

  defp mark("pickup"), do: expr(picked_up and state != :ended)

  defp way("none"), do: expr(is_nil(payment_way))
  defp way(way), do: expr(payment_way == ^way)

  defp period(period, site_id) do
    site_id
    |> Days.starts(if(period == "week", do: 6, else: 0))
    |> Enum.reduce(expr(false), fn {site_id, start}, any ->
      expr(^any or (site_id == ^site_id and placed_at >= ^start))
    end)
  end

  @doc "The ways to pay that orders of the store were placed with."
  @spec ways(keyword()) :: [String.t() | nil]
  def ways(opts) do
    Order
    |> Query.for_read(if(opts[:tenant], do: :read, else: :master_read), %{}, opts)
    |> Query.filter(not test)
    |> Query.distinct(:payment_way)
    |> Query.select([:payment_way])
    |> Ash.read!()
    |> Enum.map(& &1.payment_way)
    |> Enum.uniq()
    |> Enum.sort()
  end
end
