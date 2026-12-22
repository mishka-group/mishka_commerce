# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.SetWords do
  @moduledoc """
  What the editor says of a set of other products: what its parts cost together, what the set costs then, and how many of it
  can be sold. The sums are those of the saved price of each part, so they change with the units as they are typed.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Money
  alias MishkaCommerceWeb.FieldTypes.Money, as: Typed
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Draft, Held}

  @doc "How many of a part can be sold."
  @spec left(map()) :: String.t()
  def left(%{"to_sell" => nil}), do: gettext("Its stock is not counted")

  def left(%{"to_sell" => count}),
    do: gettext("{$count} to sell", count: Localized.number(count))

  @doc "What the units of a part cost together, or a dash while it has no price."
  @spec together(map(), String.t() | nil) :: String.t()
  def together(part, currency) do
    case cost(part) do
      nil -> "–"
      minor -> money(minor, currency)
    end
  end

  defp cost(%{"minor" => minor} = part) when is_integer(minor), do: minor * units(part)
  defp cost(_no_price), do: nil

  defp units(%{"quantity" => typed}) do
    case Integer.parse(String.trim(typed)) do
      {units, ""} when units > 0 -> units
      _unreadable -> 1
    end
  end

  defp money(minor, currency) do
    case Money.new(minor, currency) do
      {:ok, money} -> Money.format(money)
      _no_currency -> to_string(minor)
    end
  end

  @doc "What the parts add up to, and what the set costs beside that."
  @spec price(map()) :: String.t()
  def price(state) do
    %{"parts" => parts, "variants" => [variant | _more]} = Draft.held(state)
    currency = Held.about(state).currency
    sum = parts |> Enum.map(&(cost(&1) || 0)) |> Enum.sum()
    said = money(sum, currency)

    if Held.follows_parts?(state),
      do: follows(sum, percent(state), currency, said),
      else: own(Typed.read(variant["price"], currency: currency), sum, currency, said)
  end

  defp percent(state) do
    case Integer.parse(Held.text(state, :set_percent_off)) do
      {percent, ""} when percent in 0..90 -> percent
      _unreadable -> 0
    end
  end

  defp follows(sum, percent, currency, said) do
    gettext("The parts add up to {$sum}. Minus {$percent}% the set costs {$price}.",
      sum: said,
      percent: percent,
      price: money(round(sum * (100 - percent) / 100), currency)
    )
  end

  defp own({:ok, price}, sum, currency, said) when is_integer(price) and price < sum do
    gettext("The parts add up to {$sum}. Its own price, {$price}, saves the buyer {$saved}.",
      sum: said,
      price: money(price, currency),
      saved: money(sum - price, currency)
    )
  end

  defp own({:ok, price}, _sum, currency, said) when is_integer(price) do
    gettext(
      "The parts add up to {$sum}. Its own price, {$price}, is not below that, so the set saves the buyer nothing.",
      sum: said,
      price: money(price, currency)
    )
  end

  defp own(_no_price, _sum, _currency, said),
    do: gettext("The parts add up to {$sum}. Type its own price in the variant above.", sum: said)

  @doc "How many sets the parts allow now."
  @spec stock(map()) :: String.t()
  def stock(state) do
    allowed =
      for %{"to_sell" => left} = part <- Draft.held(state)["parts"],
          is_integer(left),
          do: {div(max(left, 0), units(part)), part["name"]}

    case Enum.min(allowed, fn -> nil end) do
      nil ->
        gettext("Its stock is what its parts allow and is never typed.")

      {count, name} ->
        gettext(
          "It can sell {$count} now: what its parts allow, and {$part} holds it back. An order takes the parts off the shelf.",
          count: Localized.number(count),
          part: name
        )
    end
  end
end
