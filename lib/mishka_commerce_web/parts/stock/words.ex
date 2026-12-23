# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Stock.Words do
  @moduledoc "How the Stock page names a variant, a number of units, a reason and a wait."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Bidi

  @doc "The name of the product, or the SKU while it has none."
  @spec product(map()) :: String.t()
  def product(%{name: name}) when is_binary(name) and name != "", do: name
  def product(%{sku: sku}), do: sku

  @doc "The values of its options, such as \"Moss, Large\", each kept in its own direction, or nothing."
  @spec options(map()) :: String.t() | nil
  def options(shelf), do: shelf |> values() |> Bidi.listed()

  defp values(%{option_values: %{} = values}), do: values |> Enum.sort() |> Enum.map(&elem(&1, 1))
  defp values(_plain), do: []

  @doc "What it is beside the others of its product: its options, or what stands for them when there are none."
  @spec kind_of(map()) :: String.t()
  def kind_of(%{is_set: true} = shelf), do: options(shelf) || gettext("One set")
  def kind_of(shelf), do: options(shelf) || gettext("One size")

  @doc "The product and its options on one line, each kept in its own direction: an Arabic name, then \"250 g\"."
  @spec variant(map() | nil) :: String.t()
  def variant(nil), do: gettext("A variant that is gone")

  def variant(shelf),
    do: Bidi.listed([product(shelf) | values(shelf)])

  @doc "As `variant/1`, and one with no options says so: \"Seconds box, One size\"."
  @spec whole(map() | nil) :: String.t()
  def whole(nil), do: variant(nil)
  def whole(shelf), do: Bidi.listed([product(shelf), kind_of(shelf)])

  @doc "A number of units."
  @spec units(integer()) :: String.t()
  def units(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} unit}}\n* {{{$count} units}}",
      count: count
    )
  end

  @doc "A number of variants."
  @spec variants(integer()) :: String.t()
  def variants(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} variant}}\n* {{{$count} variants}}",
      count: count
    )
  end

  @doc "A number of days."
  @spec days(integer()) :: String.t()
  def days(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} day}}\n* {{{$count} days}}",
      count: count
    )
  end

  @doc "How many buyers wait."
  @spec waits(integer()) :: String.t()
  def waits(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} buyer waits}}\n* {{{$count} buyers wait}}",
      count: count
    )
  end

  @doc "How long what is left lasts, and its color."
  @spec lasts(map()) :: {String.t(), String.t()}
  def lasts(%{state: :sold_out, coming: coming}) when coming > 0,
    do: {gettext("back soon"), "text-[#177a53]"}

  def lasts(%{state: :sold_out}), do: {gettext("nothing coming"), "text-[#a23a52]"}
  def lasts(%{lasts: nil}), do: {gettext("no sales yet"), "text-[#5c5a54]"}
  def lasts(%{lasts: days}) when days > 120, do: {gettext("over 4 months"), "text-[#5c5a54]"}
  def lasts(%{lasts: days}) when days < 14, do: {days(days), "text-[#8a5a00]"}
  def lasts(%{lasts: days}), do: {days(days), "text-[#5c5a54]"}

  @doc "The word of a change, and its tone."
  @spec kind(atom()) :: {String.t(), atom()}
  def kind(:start), do: {gettext("First stock"), :info}
  def kind(:received), do: {gettext("Received"), :ok}
  def kind(:counted), do: {gettext("Counted"), :info}
  def kind(:damaged), do: {gettext("Damaged"), :bad}
  def kind(:gift), do: {gettext("Gift or sample"), :blue}
  def kind(:correction), do: {gettext("Correction"), :mute}
  def kind(:sold), do: {gettext("Sold"), :mute}
  def kind(:returned), do: {gettext("Returned"), :ok}
  def kind(way) when way in [:moved_out, :moved_in], do: {gettext("Moved"), :mute}

  @doc "The reasons a person gives for a change."
  @spec reasons() :: [{String.t(), atom()}]
  def reasons do
    for kind <- [:counted, :received, :damaged, :gift, :correction, :start] do
      {label, _tone} = kind(kind)
      {label, kind}
    end
  end

  @doc "A change as people write it, +12 or -3, its sign kept before it on a line from right to left."
  @spec signed(integer()) :: String.t()
  def signed(units) when units > 0, do: alone("+" <> Localized.number(units))
  def signed(units), do: units |> Localized.number() |> alone()

  @doc "So many of a variant: \"2 × Moss Mug, Large\"."
  @spec times(integer(), map() | nil) :: String.t()
  def times(count, shelf),
    do: alone("#{Localized.number(count)} × #{shelf |> variant() |> alone()}")

  defp alone(text), do: [text] |> Bidi.isolated() |> hd()

  @doc """
  The units that are on the shelf and are not to sell, as open orders wait for them: those held, and those of what was sold
  ahead that came in since. Whoever counts leaves them out.
  """
  @spec set_aside(map()) :: non_neg_integer()
  def set_aside(%{on_shelf: units, to_sell: to_sell}), do: max(units - (to_sell || 0), 0)
end
