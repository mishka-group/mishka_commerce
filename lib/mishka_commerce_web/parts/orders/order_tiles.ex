# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.OrderTiles do
  @moduledoc """
  The numbers over the list of orders, the sum beside its filters and the line under it. All of them come from the counts of
  the tabs (`MishkaCommerce.Orders.Counts`), so they cost no read of their own.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Orders.OrderWords

  attr(:state, :map, required: true, doc: "the state of the table")

  @doc "The row of tiles."
  @spec tiles(map()) :: Phoenix.LiveView.Rendered.t()
  def tiles(assigns) do
    assigns = assign(assigns, :cards, assigns.state |> counts() |> cards())

    ~H"""
    <div class="mb-4">
      <Components.head_cards cards={@cards} waiting={4} testid="commerce-orders-stats" />
    </div>
    """
  end

  @doc "What the list counted, or nothing before it has."
  @spec counts(map()) :: map() | nil
  def counts(%{filter_counts: %{lane: %{"to_ship" => _counted} = counts}}), do: counts
  def counts(_not_yet), do: nil

  @doc "Whether the list shows the test orders."
  @spec tests?(map()) :: boolean()
  def tests?(%{filter_values: %{mark: "test"}}), do: true
  def tests?(_state), do: false

  @doc "How many orders the filters show and what was paid of them."
  @spec sum(map(), non_neg_integer() | nil) :: String.t() | nil
  def sum(_state, nil), do: nil

  def sum(state, total) do
    case {tests?(state), counts(state)} do
      {true, _counts} ->
        gettext("{$orders}. No total counts them.", orders: tests(total))

      {false, %{"worth" => worth}} ->
        gettext("{$orders}, {$paid} paid.",
          orders: OrderWords.orders(total),
          paid: said(Map.get(worth, tab(state), []))
        )

      {false, _none} ->
        OrderWords.orders(total)
    end
  end

  defp tab(%{filter_values: %{lane: "" <> lane}}) when lane != "", do: lane
  defp tab(_state), do: "all"

  defp tests(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} test order}}\n* {{{$count} test orders}}",
      count: count
    )
  end

  @doc "The line under the list."
  @spec foot(map(), map()) :: String.t() | nil
  def foot(%{shown: shown, total: total}, state) do
    case {tests?(state), counts(state)} do
      {true, _counts} ->
        gettext("Test orders hold no stock, pay no one and are in no report.")

      {false, %{"all" => all}} ->
        gettext(
          ".input {$total :number}\n.match $total\none {{Showing {$shown} of the {$total} latest order. {$all} in all.}}\n* {{Showing {$shown} of the {$total} latest orders. {$all} in all.}}",
          shown: shown,
          total: total || shown,
          all: all
        )

      _not_yet ->
        nil
    end
  end

  defp cards(nil), do: nil

  defp cards(counts) do
    [
      %{
        label: gettext("To ship"),
        value: Localized.number(counts["to_ship"]),
        note:
          gettext("{$held} on hold, {$packed} packed",
            held: counts["on_hold"],
            packed: counts["packed"]
          ),
        icon: "box",
        tone: if(counts["to_ship"] > 0, do: :warn, else: :ok),
        testid: "commerce-orders-stat-to-ship"
      },
      %{
        label: gettext("Awaiting payment"),
        value: Localized.number(counts["awaiting"]),
        note: failed(counts["failed"]),
        icon: "clock",
        tone: if(counts["failed"] > 0, do: :bad, else: :mute),
        testid: "commerce-orders-stat-awaiting"
      },
      %{
        label: gettext("Orders today"),
        value: Localized.number(counts["today"]),
        note: gettext("{$sales} in sales", sales: said(counts["sales"])),
        icon: "trend",
        tone: :info,
        testid: "commerce-orders-stat-today"
      },
      %{
        label: gettext("All orders"),
        value: Localized.number(counts["all"]),
        note: gettext("since the store opened, tests left out"),
        icon: "receipt",
        tone: :mute,
        testid: "commerce-orders-stat-all"
      }
    ]
  end

  defp failed(0), do: gettext("no payment failed")

  defp failed(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} failed or disputed}}\n* {{{$count} failed or disputed}}",
        count: count
      )

  @doc "Sums of money in words, one for each currency."
  @spec said([Money.t()]) :: String.t()
  def said([]), do: gettext("nothing")
  def said(sums), do: sums |> Enum.map(&Amount.words/1) |> Localized.list()
end
