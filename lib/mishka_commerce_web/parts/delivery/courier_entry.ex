# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.CourierEntry do
  @moduledoc "What the card of a courier says on Shipping (`MishkaCommerceWeb.Templates.Cards.CarrierCard`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Design

  @spec entry(map(), map()) :: map()
  def entry(%{name: name, summary: summary, why: why, state: state}, _state),
    do: %{name: name, note: why || summary, pill: pill(state)}

  defp pill(:on), do: Design.pill(:ok, gettext("Connected"))
  defp pill(:off), do: Design.pill(:mute, gettext("Not connected"))
  defp pill(:failed), do: Design.pill(:bad, gettext("Does not work"))

  @spec empty() :: String.t()
  def empty,
    do:
      gettext(
        "Your own rates work without one. A courier comes as a plugin and says its price for each cart."
      )
end
