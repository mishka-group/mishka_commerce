# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.ProductRow do
  @moduledoc """
  The words of a product in a list, out of `MishkaCommerce.Catalogue.Calculations.Listed`: its name and the line under
  it, its stock, its price, and the map its card draws.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaGervaz.Helpers, only: [resolve_label: 1]

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.Shared.Money, as: MoneyWords
  alias MishkaCommerceWeb.Shared.StoreName
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Table.Templates.Shared

  @doc "What the product is called."
  @spec name(map()) :: String.t()
  def name(%{listed: %{name: name}}) when is_binary(name) and name != "", do: name
  def name(_unnamed), do: gettext("No name yet")

  @doc "A move of its row's menu, with the line of the action's `extra` that says what it does."
  @spec menu_item(map(), map(), term()) :: Phoenix.LiveView.Rendered.t()
  def menu_item(%{id: id}, %{event: event, ui: ui}, target) do
    assigns = %{
      __changed__: nil,
      event: event,
      values: JSON.encode!(%{id: id}),
      icon: ui.icon,
      label: resolve_label(ui.label),
      note: resolve_label(ui.extra.note),
      target: target
    }

    ~H"""
    <UIAdapter.menu_item
      icon={@icon}
      label={@label}
      note={@note}
      phx-click="custom_event"
      phx-value-event={@event}
      phx-value-values={@values}
      phx-target={@target}
    />
    """
  end

  @doc "Its photo, or its tile."
  @spec look(map()) :: MishkaCommerce.Catalogue.Look.t()
  def look(%{listed: %{look: look}}), do: look

  @doc "What stands before the line, in colour: the buyers who asked to be told."
  @spec mark(map()) :: String.t() | nil
  def mark(%{listed: %{waiting: 0}}), do: nil
  def mark(%{listed: %{waiting: count}}), do: waiting_words(count)

  @doc "How many buyers asked to be told when it is back."
  @spec waiting_words(pos_integer()) :: String.t()
  def waiting_words(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} buyer waits}}\n* {{{$count} buyers wait}}",
        count: count
      )

  @doc "The line under the name: its variants, its type and its tagline."
  @spec sub(map()) :: String.t()
  def sub(%{listed: listed, type: type}), do: Bidi.dotted([kind(listed), type, listed.line])

  defp kind(%{set?: true}), do: gettext("a set")
  defp kind(%{variants: count}), do: variants_words(count)

  @doc "A count of variants in words."
  @spec variants_words(non_neg_integer()) :: String.t()
  def variants_words(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} variant}}\n* {{{$count} variants}}",
        count: count
      )

  @doc "Its stock as the column draws it (`MishkaCommerceWeb.Templates.Columns.Stock`)."
  @spec stock(map()) :: map()
  def stock(%{listed: %{units: nil}}),
    do: %{
      title: gettext("Not counted"),
      states: [],
      note: gettext("always for sale"),
      tone: :mute
    }

  def stock(%{listed: %{units: units, shelves: states}, status: status}) do
    {tone, note} = note(status, states)
    %{title: to_sell(units), states: states, note: note, tone: tone}
  end

  @doc "Units to sell in words."
  @spec to_sell(non_neg_integer()) :: String.t()
  def to_sell(units), do: gettext("{$count} to sell", count: Localized.number(units))

  defp note(status, _states) when status != :live, do: {:mute, gettext("not on the site")}

  defp note(:live, states) do
    all = length(states)

    case Enum.frequencies(states) do
      %{sold_out: ^all} ->
        {:bad, gettext("sold out")}

      %{sold_out: out} ->
        {:warn, gettext("{$count} of {$all} sold out", count: out, all: all)}

      %{low: low} ->
        {:warn, gettext("{$count} low", count: low)}

      _in_stock ->
        {:ok, gettext("all in stock")}
    end
  end

  @doc "Its price, or the lowest and the highest of its variants."
  @spec price(map()) :: MishkaCommerce.Money.t() | {term(), term()} | nil
  def price(%{listed: %{from: money, to: money}}), do: money
  def price(%{listed: %{from: from, to: to}}), do: {from, to}

  @doc "Its price in words."
  @spec price_words(map()) :: String.t() | nil
  def price_words(product), do: product |> price() |> MoneyWords.words()

  @doc "The names of the collections it is in."
  @spec collections(map()) :: [String.t()]
  def collections(%{collections: collections}), do: Enum.map(collections, & &1.name)

  @doc "The units of it that left in 30 days."
  @spec sold(map()) :: String.t()
  def sold(%{listed: %{sold: units}}), do: Localized.number(units)

  @doc "What the gallery's card draws."
  @spec card(map(), map()) :: map()
  def card(product, state) do
    %{note: note} = stock = stock(product)

    %{
      name: name(product),
      sub: sub(product),
      mark: mark(product),
      look: look(product),
      state: product.status,
      price: price(product),
      stock: stock.title,
      stock_note: note,
      stock_tone: stock.tone,
      stock_states: stock.states,
      store: if(Shared.across_tenants?(state), do: StoreName.of(product.site_id))
    }
  end
end
