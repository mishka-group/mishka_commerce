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
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.SetPrice
  alias MishkaCommerceWeb.FieldTypes.Money, as: Typed
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Draft, Held}

  @doc "How many of a part can be sold."
  @spec left(map()) :: String.t()
  def left(%{"to_sell" => nil}), do: gettext("Its stock is not counted")

  def left(%{"to_sell" => count}),
    do: gettext("{$count} to sell", count: count)

  @doc "What the units of a part cost together, or a dash while it has no price."
  @spec together(map()) :: String.t()
  def together(part) do
    case cost(part) do
      nil -> "–"
      cost -> Amount.words(cost)
    end
  end

  defp cost(%{"price" => price} = part),
    do: with(%Money{} = one <- Amount.held(price), do: Money.mult!(one, units(part)))

  defp units(%{"quantity" => typed}) do
    case Integer.parse(String.trim(typed)) do
      {units, ""} when units > 0 -> units
      _unreadable -> 1
    end
  end

  @doc "What the parts add up to, and what the set costs beside that."
  @spec price(map()) :: String.t()
  def price(state) do
    %{"parts" => parts, "variants" => [variant | _more]} = Draft.held(state)
    currency = Held.about(state).currency

    case for(part <- parts, cost = cost(part), do: {cost, 1}) do
      [] -> beside(nil, variant, currency, state)
      costs -> costs |> Amount.sum() |> beside(variant, currency, state)
    end
  end

  defp beside(sum, variant, currency, state) do
    if Held.follows_parts?(state),
      do: follows(sum, percent(state), said(sum, currency)),
      else: variant["price"] |> own_price(currency) |> own(sum, said(sum, currency))
  end

  defp said(%Money{} = sum, _currency), do: Amount.words(sum)
  defp said(nil, nil), do: Localized.number(0)
  defp said(nil, currency), do: currency |> Money.zero() |> Amount.words()

  defp own_price(typed, currency) do
    case Typed.read(typed, kept: :amount, currency: currency) do
      {:ok, price} -> price
      {:error, _unreadable} -> nil
    end
  end

  defp percent(state) do
    case Integer.parse(Held.text(state, :set_percent_off)) do
      {percent, ""} when percent in 0..90 -> percent
      _unreadable -> 0
    end
  end

  defp follows(sum, percent, said) do
    gettext("The parts add up to {$sum}. Minus {$percent}% the set costs {$price}.",
      sum: said,
      percent: percent,
      price: if(sum, do: [{sum, 1}] |> SetPrice.sum(percent) |> Amount.words(), else: said)
    )
  end

  defp own(nil, _sum, said),
    do: gettext("The parts add up to {$sum}. Type its own price in the variant above.", sum: said)

  defp own(price, sum, said) do
    if sum && Amount.compare(price, sum) == :lt do
      gettext("The parts add up to {$sum}. Its own price, {$price}, saves the buyer {$saved}.",
        sum: said,
        price: Amount.words(price),
        saved: sum |> Money.sub!(price) |> Amount.words()
      )
    else
      gettext(
        "The parts add up to {$sum}. Its own price, {$price}, is not below that, so the set saves the buyer nothing.",
        sum: said,
        price: Amount.words(price)
      )
    end
  end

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
          count: count,
          part: name
        )
    end
  end
end
