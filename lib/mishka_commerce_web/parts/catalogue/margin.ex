# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Margin do
  @moduledoc "What one unit leaves the store after its cost, and the weight of a parcel, in words."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount

  @pound 453.59237
  @ounce 28.349523125

  @typedoc "The amount left, and which share of the price it is."
  @type t :: %{left: Money.t(), share: float()}

  @doc "What is left of `price` after its cost, or nothing while one of them is not known."
  @spec of(Money.t() | nil, Money.t() | nil) :: t() | nil
  def of(%Money{} = price, %Money{} = cost) do
    if Money.positive?(price) do
      left = Money.sub!(price, cost)
      %{left: left, share: left.amount |> Decimal.div(price.amount) |> Decimal.to_float()}
    end
  end

  def of(_price, _cost), do: nil

  @doc "The amount left with its share, `$17.40 (62%)`."
  @spec words(t()) :: String.t()
  def words(%{left: left} = margin), do: "#{Amount.words(left)} (#{share(margin)})"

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
