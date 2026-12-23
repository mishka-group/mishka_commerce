# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.Details do
  @moduledoc """
  The "Store details" card of the Settings page (`MishkaCommerce.Store.Hooks.DetailsSection`): who the store
  is on paper and what it counts in, and a window whose mishka_gervaz form
  (`MishkaCommerce.Store.StoreProfile`) changes them. The currency has a window of its own
  (`MishkaCommerce.Store.CurrencyForm`), offered only while the store holds no amount
  (`MishkaCommerce.Store.Validations.NoAmounts`). A change made on another page shows at once.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCmsCore.Helpers, only: [path: 2]

  alias MishkaCmsCore.Helpers, as: CoreHelpers
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Helpers.{Bidi, TimeZones}
  alias MishkaCommerce.Money
  alias MishkaCommerce.Store.{CurrencyForm, StoreProfile}
  alias MishkaCommerce.Store.Validations.NoAmounts
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.FieldTypes.Countries
  alias MishkaCommerceWeb.Shared.FormWindow
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Toast

  @window "commerce-settings-details"
  @currency "commerce-settings-currency"

  @impl true
  def mount(socket), do: {:ok, assign(socket, window: @window, currency: @currency, profile: nil)}

  @impl true
  def update(%{heard: {:commerce, "store", _moment, _about}}, socket), do: {:ok, read(socket)}

  def update(%{heard: {:form_saved, _mode, %StoreProfile{}}}, socket) do
    Toast.send_toast(
      :ok,
      gettext("The details of {$store} are saved.", store: socket.assigns.context.site_name)
    )

    {:ok, read(socket)}
  end

  def update(%{heard: {:form_saved, _mode, %CurrencyForm{currency: code}}}, socket) do
    Toast.send_toast(
      :ok,
      gettext("{$store} charges in {$currency} now.",
        store: socket.assigns.context.site_name,
        currency: Money.currency_name(code)
      )
    )

    {:ok, read(socket)}
  end

  def update(%{heard: _message}, socket), do: {:ok, socket}

  def update(assigns, socket) do
    new_socket = assign(socket, assigns)

    case new_socket.assigns.profile do
      nil -> {:ok, read(new_socket)}
      _read_already -> {:ok, new_socket}
    end
  end

  defp read(%{assigns: %{context: %{site_id: site_id, actor: actor}}} = socket) do
    profile =
      MishkaCommerce.store_profile!(
        tenant: site_id,
        actor: actor,
        load: :look,
        not_found_error?: false
      )

    assign(socket,
      profile: profile,
      about: about(site_id),
      fixed_currency?: NoAmounts.any?(site_id)
    )
  end

  # The shop's address, and the site's tagline after it when it has one.
  defp about(site_id) do
    Bidi.dotted([address(SiteState.get(site_id)), Settings.get("site.tagline", nil, site_id)])
  end

  defp address({:ok, %{host: host}}),
    do: host |> CoreHelpers.site_url("/") |> String.trim_trailing("/")

  defp address({:error, :not_found}), do: nil

  defp facts(profile, site_id) do
    [main | _others] = Languages.site(site_id)

    columns = [
      [
        {"legal-name", gettext("Legal name"), profile.legal_name},
        {"address", gettext("Address"), profile.address},
        {"country", gettext("Country"),
         profile.home_country && Countries.name(profile.home_country)},
        {"phone", gettext("Phone"), profile.phone}
      ],
      [
        {"currency", gettext("Currency"),
         "#{profile.currency}, #{Money.currency_name(profile.currency)}"},
        {"language", gettext("Main language"), Languages.name(main)},
        {"time-zone", gettext("Time zone"), TimeZones.name(profile.time_zone)},
        {"weights", gettext("Weights"), weights(profile.weight_unit)}
      ]
    ]

    for column <- columns do
      for {key, label, value} <- column,
          do: %{key: key, label: label, value: value || gettext("Not set"), empty: is_nil(value)}
    end
  end

  defp weights(:metric), do: gettext("Grams and kilograms")
  defp weights(:imperial), do: gettext("Ounces and pounds")
end
