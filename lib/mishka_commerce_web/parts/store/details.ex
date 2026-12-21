# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.Details do
  @moduledoc """
  The "Store details" card of the Settings page (`MishkaCommerce.Store.Hooks.DetailsSection`): who the store
  is on paper and what it counts in, and a drawer whose mishka_gervaz form
  (`MishkaCommerce.Store.StoreProfile`) changes them. A change made on another page shows at once.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCmsCore.CoreComponents, only: [icon: 1]
  import MishkaCmsCore.Helpers, only: [path: 2]

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCoreWeb.Live.Admin.Windows
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaGervaz.Toast

  @drawer "commerce-settings-details"

  @impl true
  def mount(socket), do: {:ok, assign(socket, drawer: @drawer, profile: nil, round: 0)}

  @impl true
  def update(%{heard: {:commerce, "store", _moment, _about}}, socket), do: {:ok, read(socket)}

  def update(%{heard: {:form_saved, _mode, %StoreProfile{}}}, socket) do
    Toast.send_toast(
      :ok,
      gettext("The details of {$store} are saved.", store: socket.assigns.context.site_name)
    )

    {:ok, socket |> closed() |> read()}
  end

  def update(%{heard: {:form_cancelled, StoreProfile}}, socket), do: {:ok, closed(socket)}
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
      MishkaCommerce.store_profile!(tenant: site_id, actor: actor, not_found_error?: false)

    assign(socket, :profile, profile)
  end

  # A new round starts the form over from what is saved.
  defp closed(socket) do
    send(self(), {:settings_window, :close, @drawer})
    update(socket, :round, &(&1 + 1))
  end

  @impl true
  def handle_event("change", _params, socket) do
    send(self(), {:settings_window, :open, @drawer, :drawer})
    {:noreply, socket}
  end

  defp facts(profile, site_id) do
    [
      [
        {"legal-name", gettext("Legal name"), profile.legal_name},
        {"address", gettext("Address"), profile.address},
        {"phone", gettext("Phone"), profile.phone}
      ],
      [
        {"currency", gettext("Currency"), profile.currency},
        {"language", gettext("Main language"),
         site_id |> Languages.site() |> List.first() |> Languages.name()},
        {"time-zone", gettext("Time zone"), profile.time_zone},
        {"weights", gettext("Weights"), weights(profile.weight_unit)}
      ]
    ]
  end

  defp weights(:metric), do: gettext("Grams and kilograms")
  defp weights(:imperial), do: gettext("Ounces and pounds")
end
