# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Margin do
  @moduledoc "What one unit leaves the store after its cost, and the weight of a parcel, in words."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Money

  @pound 453.59237
  @ounce 28.349523125

  @typedoc "The amount left, and which share of the price it is."
  @type t :: %{left: Money.t(), share: float()}

  @doc "What is left of `price` after a cost in the same smallest unit, or nothing while one of them is not known."
  @spec of(Money.t() | nil, integer() | nil) :: t() | nil
  def of(%Money{minor: price} = money, cost) when is_integer(cost) and price > 0,
    do: %{left: %{money | minor: price - cost}, share: (price - cost) / price}

  def of(_price, _cost), do: nil

  @doc "The amount left with its share, `$17.40 (62%)`."
  @spec words(t()) :: String.t()
  def words(%{left: left} = margin), do: "#{Money.format(left)} (#{share(margin)})"

  @doc "The share alone, `62%`."
  @spec share(t()) :: String.t()
  def share(%{share: share}), do: Localized.number(Float.round(share, 2), format: :percent)

  @doc "A weight in grams as the store writes weights: grams and kilograms, or ounces and pounds."
  @spec weight(non_neg_integer(), :metric | :imperial) :: String.t()
  def weight(grams, :imperial) when grams >= @pound,
    do: gettext("{$weight} lb", weight: Localized.number(Float.round(grams / @pound, 2)))

  def weight(grams, :imperial),
    do: gettext("{$weight} oz", weight: Localized.number(Float.round(grams / @ounce, 1)))

  def weight(grams, _metric) when grams >= 1000,
    do: gettext("{$weight} kg", weight: Localized.number(Float.round(grams / 1000, 2)))

  def weight(grams, _metric), do: gettext("{$weight} g", weight: Localized.number(grams))
end
