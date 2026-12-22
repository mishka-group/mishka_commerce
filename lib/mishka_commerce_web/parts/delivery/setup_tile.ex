# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.SetupTile do
  @moduledoc "The tile of the delivery under \"Set up elsewhere\" of the Settings page (`MishkaCommerce.Delivery.Hooks.ShippingTile`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Delivery
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.Parts.Delivery.Words
  alias MishkaCommerceWeb.Parts.Store.SetupTile

  @doc "To how many countries the store delivers, and whether a buyer at home can finish the checkout."
  @spec tile(map()) :: Phoenix.LiveView.Rendered.t()
  def tile(%{context: %{site_id: site_id}} = assigns) do
    assigns =
      assign(assigns, ready: Delivery.ready(site_id), countries: map_size(Delivery.held(site_id)))

    ~H"""
    <SetupTile.tile
      title={gettext("Shipping")}
      sub={said(@ready, @countries)}
      icon="truck"
      path="/admin/dashboard/commerce/shipping"
      state={pill(@ready)}
      testid="commerce-settings-tile-shipping"
    />
    """
  end

  defp said(_ready, 0), do: gettext("No zone yet, so nobody can finish the checkout")

  defp said({:missing, :no_zone}, _some),
    do: gettext("Your own country is in no zone that delivers")

  defp said({:missing, :no_rate}, _some), do: gettext("Your own country has no rate on offer")
  defp said(:ok, count), do: gettext("Zones for {$countries}", countries: Words.countries(count))

  defp pill(:ok), do: Design.pill(:ok, gettext("Ready"))
  defp pill(_missing), do: Design.pill(:warn, gettext("To do"))
end
