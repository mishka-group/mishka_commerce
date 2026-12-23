# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.ProductTiles do
  @moduledoc """
  The numbers over the products list, from the counts of its tabs (`MishkaCommerce.Catalogue.counts/1`), so they cost
  no read of their own and move with every change of a row. Grey while they are counted.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerceWeb.Components

  attr(:state, :map, required: true, doc: "the state of the table")

  @doc "The row of tiles."
  @spec tiles(map()) :: Phoenix.LiveView.Rendered.t()
  def tiles(assigns) do
    assigns = assign(assigns, :cards, assigns.state |> counts() |> cards())

    ~H"""
    <div class="mb-4">
      <Components.head_cards cards={@cards} waiting={4} testid="commerce-products-stats" />
    </div>
    """
  end

  @doc "What the list counted, or nothing before it has."
  @spec counts(map()) :: map() | nil
  def counts(%{filter_counts: %{state: %{"live" => _counted} = counts}}), do: counts
  def counts(_not_yet), do: nil

  @doc "The line under the list: how many are shown, and how many there are in all."
  @spec foot(map(), map()) :: String.t() | nil
  def foot(%{shown: shown, total: total}, state) do
    with %{} = all <- counts(state) do
      gettext(
        ".input {$variants :number}\n.match $variants\none {{Showing {$shown} of {$total} products. {$all} in all, with {$variants} variant on sale.}}\n* {{Showing {$shown} of {$total} products. {$all} in all, with {$variants} variants on sale.}}",
        shown: Localized.number(shown),
        total: Localized.number(total || shown),
        all: Localized.number(all[""] || 0),
        variants: all["variants"] || 0
      )
    end
  end

  defp cards(nil), do: nil

  defp cards(counts) do
    [
      %{
        label: gettext("Live products"),
        value: Localized.number(counts["live"]),
        note: drafts(counts["draft"]),
        icon: "tag",
        testid: "commerce-products-stat-live"
      },
      %{
        label: gettext("Variants on sale"),
        value: Localized.number(counts["variants"]),
        note: gettext("each has its own SKU and stock"),
        icon: "layers",
        tone: :mute,
        testid: "commerce-products-stat-variants"
      },
      %{
        label: gettext("Low or sold out"),
        value: Localized.number(counts["low"]),
        note: sold_out(counts["sold_out_variants"]),
        icon: "warn",
        tone: low_tone(counts),
        testid: "commerce-products-stat-low"
      },
      %{
        label: gettext("In no collection"),
        value: Localized.number(counts["loose"]),
        note: loose(counts["loose"]),
        icon: "search",
        tone: if(counts["loose"] == 0, do: :ok, else: :warn),
        testid: "commerce-products-stat-loose"
      }
    ]
  end

  defp low_tone(%{"sold_out_variants" => sold_out}) when sold_out > 0, do: :bad
  defp low_tone(%{"low" => low}) when low > 0, do: :warn
  defp low_tone(_enough), do: :ok

  defp loose(0), do: gettext("every live product has a page to be found on")
  defp loose(_some), do: gettext("live, and found by search only")

  defp drafts(0), do: gettext("no draft waits")

  defp drafts(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} draft not on the site}}\n* {{{$count} drafts not on the site}}",
        count: count
      )

  defp sold_out(0), do: gettext("no variant is sold out")

  defp sold_out(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} variant sold out}}\n* {{{$count} variants sold out}}",
        count: count
      )
end
