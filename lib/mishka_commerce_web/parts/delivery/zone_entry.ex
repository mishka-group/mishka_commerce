# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.ZoneEntry do
  @moduledoc "What the card of a zone says on Shipping (`MishkaCommerceWeb.Templates.Cards.ZoneCard`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Delivery.Kinds
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.Parts.Delivery.Words

  @spec entry(map(), map()) :: map()
  def entry(%{rates: rates, countries: countries} = zone, _state) do
    %{
      name: zone.name,
      look: zone.look,
      places: places(countries),
      count: Words.rates(length(rates)),
      note: gettext("{$count} offered", count: Localized.number(zone.offered_count)),
      on?: not zone.paused,
      blocked?: not zone.paused and zone.offered_count == 0,
      rates: Enum.map(rates, &rate(&1, zone))
    }
  end

  defp places([_one]), do: gettext("One country")

  defp places(countries),
    do: Bidi.dotted([Words.countries(length(countries)), Words.named(countries)])

  defp rate(%{id: id, name: name, offered: offered} = rate, zone) do
    %{
      id: id,
      name: name,
      days: rate.takes,
      price: Kinds.words(rate, zone.weight_unit),
      pill: Words.rate_pill(rate, zone),
      on?: offered,
      switch:
        if(offered,
          do: gettext("Stop offering {$rate}", rate: name),
          else: gettext("Offer {$rate} again", rate: name)
        ),
      edit: gettext("Change {$rate}", rate: name)
    }
  end

  @spec more() :: String.t()
  def more, do: gettext("Show more zones")

  @spec empty() :: String.t()
  def empty,
    do: gettext("Make the first one: a group of countries, such as your own, with its rates.")
end
