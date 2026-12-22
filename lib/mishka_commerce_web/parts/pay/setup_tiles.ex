# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Pay.SetupTiles do
  @moduledoc "The tiles of the pay area under \"Set up elsewhere\" of the Settings page (`MishkaCommerce.Pay.Hooks.PaymentsTile`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.Tax
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.Parts.Store.SetupTile
  alias MishkaPay.Provider

  @doc "What a buyer can pay with, and whether tax is collected."
  @spec tiles(map()) :: Phoenix.LiveView.Rendered.t()
  def tiles(%{context: %{site_id: site_id}} = assigns) do
    assigns =
      assign(assigns,
        ways: site_id |> Pay.ways() |> Enum.map(& &1.label),
        tax: Tax.service(site_id),
        account: Tax.account(site_id)
      )

    ~H"""
    <div class="contents">
      <SetupTile.tile
        title={gettext("Payments")}
        sub={ways_said(@ways)}
        icon="card"
        path="/admin/dashboard/commerce/payments"
        state={ways_pill(@ways)}
        testid="commerce-settings-tile-payments"
      />
      <SetupTile.tile
        title={gettext("Tax")}
        sub={tax_said(@tax, @account)}
        icon="percent"
        path="/admin/dashboard/commerce/tax"
        state={tax_pill(@tax)}
        testid="commerce-settings-tile-tax"
      />
    </div>
    """
  end

  defp ways_said([]), do: gettext("No way to pay is offered yet")
  defp ways_said(ways), do: Localized.list(ways)

  defp ways_pill([]), do: Design.pill(:warn, gettext("To do"))
  defp ways_pill(_ways), do: Design.pill(:ok, gettext("Ready"))

  defp tax_said({:ok, _service}, {:ok, %{provider: provider}}),
    do: gettext("Worked out by {$service}", service: Provider.label_of(provider))

  defp tax_said({:ok, service}, _account),
    do: gettext("Worked out by {$service}", service: service.info().label)

  defp tax_said({_off_or_broken, sentence}, _account), do: sentence

  defp tax_pill({:ok, _service}), do: Design.pill(:ok, gettext("Ready"))
  defp tax_pill({:broken, _why}), do: Design.pill(:bad, gettext("Does not work"))
  defp tax_pill({:off, _why}), do: Design.pill(:mute, gettext("Off"))
end
