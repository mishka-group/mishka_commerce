# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.Pause do
  @moduledoc """
  The card that pauses the store and opens it, on the Settings page. Its buttons are events of the page
  (`"pause_store"`, `"open_store"`), which asks first and draws the band of a paused store at its top.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Components

  @impl true
  def mount(socket), do: {:ok, assign(socket, :state, nil)}

  @impl true
  def update(%{heard: {:commerce, "store", _moment, _about}}, socket), do: {:ok, read(socket)}
  def update(%{heard: _message}, socket), do: {:ok, socket}

  def update(assigns, socket) do
    new_socket = socket |> assign(assigns) |> read()
    {:ok, new_socket}
  end

  defp read(%{assigns: %{context: %{site_id: site_id}}} = socket) do
    case MishkaCommerce.public_store_profile!(tenant: site_id, not_found_error?: false) do
      nil -> assign(socket, :state, nil)
      %{state: state} -> assign(socket, :state, state)
    end
  end

  defp words(:open),
    do: %{
      title: gettext("Pause the store"),
      text: gettext("For a holiday or a stock count. The shop stays visible."),
      button: gettext("Pause"),
      event: "pause_store"
    }

  defp words(:paused),
    do: %{
      title: gettext("The store is paused"),
      text: gettext("Visitors can look, and nobody can buy."),
      button: gettext("Open again"),
      event: "open_store"
    }

  defp words(:setting_up),
    do: %{
      title: gettext("The store is not open yet"),
      text:
        gettext("Nobody can buy until you open it. It needs its legal name and address first."),
      button: gettext("Open the store"),
      event: "open_store"
    }

  defp words(:closed),
    do: %{
      title: gettext("The store is closed"),
      text: gettext("Its orders and papers are kept."),
      button: nil,
      event: nil
    }

  @impl true
  def render(assigns) do
    ~H"""
    <section
      id={@id}
      class="rounded-2xl border border-[#f3d4d0] bg-white p-5 shadow-[0_1px_2px_rgba(30,28,24,0.04)]"
      data-testid="commerce-settings-pause"
      hidden={!@state}
    >
      <div :if={@state} class="flex flex-wrap items-center gap-3">
        <div class="min-w-[180px] flex-1">
          <h2 class={["m-0 text-base font-semibold text-[#17161a]", Components.space_font()]}>
            {words(@state).title}
          </h2>
          <div class="mt-0.5 text-[11.5px] font-medium text-[#6f6d68]">{words(@state).text}</div>
        </div>
        <Components.action_button
          :if={words(@state).event}
          variant={if @state == :open, do: :small, else: :primary}
          phx-click={words(@state).event}
          data-testid="commerce-settings-pause-button"
        >
          {words(@state).button}
        </Components.action_button>
      </div>
    </section>
    """
  end
end
