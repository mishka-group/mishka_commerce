# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Near do
  @moduledoc """
  Whether a buyer is near enough for the store's own delivery (`MishkaCommerce.Delivery.LocalDelivery`).

  ## By postcode

  Capitals, spaces and hyphens do not matter to a buyer, and the parts of a postcode do:

    * an entry of digits is the beginning of a postcode: `972` takes `97214` and `97214-1234`;
    * one with letters is a whole part of it: `E1` takes `E1 6AN`, and neither `E10 5AB` nor `E1W 1AA`;
    * one of two parts is the beginning of the second: `E1 6` takes `E1 6AN`.

  A buyer who types no space has said no parts, so the entry is the beginning of what they typed. In the United Kingdom the
  space is put back first, since the last part there is always a digit and two letters.

  ## By distance

  By what a plugin measured (`MishkaCommerce.Plugin.Distance`). What nobody measured is not near.
  """

  alias MishkaCommerce.Delivery.{LocalDelivery, Request}

  @typedoc "`:postcode` and `:distance` are what the buyer still has to say."
  @type said :: :near | :outside | :not_measured | :postcode | :distance

  @doc "Whether the address of the request is in the area. `measures?` says whether a plugin of the store measures distances."
  @spec said(LocalDelivery.t(), Request.t(), boolean()) :: said()
  def said(%{by: :postcode}, %{postcode: code}, _measures?) when code in [nil, ""], do: :postcode

  def said(%{by: :postcode, postcodes: entries}, %{postcode: code, country: country}, _measures?) do
    typed = code |> parts() |> spaced(country)
    if Enum.any?(entries, &in?(parts(&1), typed)), do: :near, else: :outside
  end

  def said(%{by: :distance, distance: most}, %{distance: far}, _measures?)
      when is_number(far) and far <= most,
      do: :near

  def said(%{by: :distance}, %{distance: far}, _measures?) when is_number(far), do: :outside

  def said(%{by: :distance}, request, true),
    do: if(addressed?(request), do: :not_measured, else: :distance)

  def said(%{by: :distance}, _request, _nothing_measures), do: :not_measured

  @doc "Whether the buyer said more than a country, so there is something to measure to."
  @spec addressed?(Request.t()) :: boolean()
  def addressed?(%{postcode: code, city: city, line1: line}),
    do: Enum.any?([code, city, line], &(&1 not in [nil, ""]))

  defp parts(code), do: code |> String.upcase() |> String.split([" ", "-"], trim: true)

  defp spaced([whole], "GB") do
    case Regex.run(~r/\A(.{2,4})(\d[A-Z]{2})\z/, whole) do
      [_all, first, last] -> [first, last]
      nil -> [whole]
    end
  end

  defp spaced(typed, _country), do: typed

  defp in?(entry, [typed]), do: String.starts_with?(typed, Enum.join(entry))
  defp in?(entry, entry), do: true

  defp in?([entry], [first | _rest] = typed) do
    if entry =~ ~r/\A\d+\z/,
      do: typed |> Enum.join() |> String.starts_with?(entry),
      else: entry in [first, Enum.join(typed)]
  end

  defp in?(entry, typed),
    do: typed |> Enum.join(" ") |> String.starts_with?(Enum.join(entry, " "))
end
