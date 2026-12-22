# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.Words do
  @moduledoc "How the pages of the delivery say a zone, a rate, a place and the store's own delivery."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Delivery.{Kinds, Places, Rates}
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.FieldTypes.Countries

  @named 4

  @doc "The page of a zone."
  @spec path(map()) :: String.t()
  def path(%{id: id}), do: "/admin/dashboard/commerce/shipping/zones/" <> id

  @doc "How many countries, `27 countries`."
  @spec countries(non_neg_integer()) :: String.t()
  def countries(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} country}}\n* {{{$count} countries}}",
      count: count
    )
  end

  @doc "How many rates, `2 rates`."
  @spec rates(non_neg_integer()) :: String.t()
  def rates(count) do
    gettext(".input {$count :number}\n.match $count\none {{{$count} rate}}\n* {{{$count} rates}}",
      count: count
    )
  end

  @doc "How many postcodes, `6 postcodes`."
  @spec postcodes(non_neg_integer()) :: String.t()
  def postcodes(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} postcode}}\n* {{{$count} postcodes}}",
      count: count
    )
  end

  @doc "The first countries of a zone by name, and how many more."
  @spec named([String.t()]) :: String.t()
  def named(codes) do
    {rest, codes} = Enum.split_with(codes, &(&1 == Places.rest()))

    names =
      (codes |> Enum.map(&Countries.name/1) |> Localized.sort_by(& &1)) ++
        Enum.map(rest, &Countries.name/1)

    case Enum.split(names, @named) do
      {names, []} -> Localized.list(names)
      {names, more} -> Localized.list(names ++ [gettext("{$count} more", count: length(more))])
    end
  end

  @doc "Whether a zone delivers."
  @spec zone_pill(map()) :: Design.entry()
  def zone_pill(%{paused: true}), do: Design.pill(:mute, gettext("Paused"))
  def zone_pill(_zone), do: Design.pill(:ok, gettext("Delivers"))

  @doc "Whether a buyer can pick a rate."
  @spec rate_pill(map(), map()) :: Design.entry()
  def rate_pill(_rate, %{paused: true}), do: Design.pill(:mute, gettext("Paused"))
  def rate_pill(%{offered: true}, _zone), do: Design.pill(:ok, gettext("Offered"))
  def rate_pill(_rate, _zone), do: Design.pill(:mute, gettext("Off"))

  @doc "To whom the store brings orders itself."
  @spec area(map() | nil, :metric | :imperial) :: String.t()
  def area(nil, _unit), do: gettext("Not set yet")
  def area(%{by: :postcode, postcodes: codes}, _unit), do: postcodes(length(codes))

  def area(%{distance: far}, unit),
    do: gettext("Up to {$distance}", distance: distance(far, unit))

  @doc "A distance as the store writes it."
  @spec distance(pos_integer(), :metric | :imperial) :: String.t()
  def distance(far, :imperial) do
    gettext(".input {$count :number}\n.match $count\none {{{$count} mile}}\n* {{{$count} miles}}",
      count: far
    )
  end

  def distance(far, _metric), do: gettext("{$far} km", far: Localized.number(far))

  @doc "What the store's own delivery is, in one line: its area, its price and the smallest order."
  @spec local(map(), :metric | :imperial) :: String.t()
  def local(%{price_minor: price, from_minor: from, currency: currency} = local, unit) do
    [area(local, unit), Kinds.amount(price, currency), from(from, currency)]
    |> Enum.filter(& &1)
    |> Enum.join(" · ")
  end

  defp from(0, _currency), do: nil

  defp from(minor, currency),
    do: gettext("from an order of {$amount}", amount: Kinds.amount(minor, currency))

  @doc "How soon an order can be fetched, to pick from."
  @spec ready_choices() :: [{String.t(), atom()}]
  def ready_choices, do: choices([:hour, :two_hours, :four_hours, :next_day], &Rates.ready/1)

  @doc "When the store's own delivery arrives, to pick from."
  @spec arrives_choices() :: [{String.t(), atom()}]
  def arrives_choices, do: choices([:same, :next, :pick], &Rates.arrives/1)

  defp choices(values, words), do: Enum.map(values, &{capital(words.(&1)), &1})

  @doc "The words with a capital, for one that begins a line."
  @spec capital(String.t()) :: String.t()
  def capital(words) do
    {first, rest} = String.split_at(words, 1)
    String.upcase(first) <> rest
  end
end
