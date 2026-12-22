# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.Changes do
  @moduledoc """
  The "Last changes" card of the Settings page: who changed what, and in which area, in this store, newest first
  (`MishkaCommerce.Store.Helpers.Changes`), and the way to the CMS's Activity for who may open it.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCmsCore.Helpers, only: [path: 2]

  alias MishkaCmsCore.{Localized, Settings}
  alias MishkaCommerce.Store.Helpers.Changes
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Shared.DoneBy

  @shown 6

  @impl true
  def update(%{heard: {:commerce, "store", _moment, _about}}, socket), do: {:ok, read(socket)}
  def update(%{heard: _message}, socket), do: {:ok, socket}

  def update(%{context: %{actor: actor}} = assigns, socket) do
    new_socket = assign(socket, assigns)

    case new_socket.assigns do
      %{changes: _read_already} ->
        {:ok, new_socket}

      _first ->
        activity? =
          Settings.permitted?(%{permission: ["admin:dashboard:runtime:activity"]}, actor)

        read_socket = new_socket |> assign(:activity?, activity?) |> read()
        {:ok, read_socket}
    end
  end

  defp read(%{assigns: %{context: %{site_id: site_id, actor: actor}}} = socket),
    do: assign(socket, :changes, Changes.last(site_id, actor, @shown))

  @impl true
  def render(assigns) do
    ~H"""
    <section id={@id} class={[Components.surface(), "p-5"]} data-testid="commerce-settings-changes">
      <Components.card_head
        title={gettext("Last changes")}
        sub={gettext("Who changed what in this store.")}
        class=""
      />
      <p :if={@changes == []} class="mt-3 mb-0 text-[12.5px] font-medium text-[#6f6d68]">
        {gettext("Nothing was changed yet.")}
      </p>
      <ol :if={@changes != []} class="m-0 mt-2.5 list-none p-0">
        <li
          :for={change <- @changes}
          class="flex gap-2.5 border-b border-[#f0efea] py-[9px] last:border-b-0"
        >
          <span aria-hidden="true" class="mt-1.5 size-[7px] flex-none rounded-full bg-[#5b57d6]"></span>
          <span class="min-w-0 flex-1">
            <span class="block text-xs font-semibold [overflow-wrap:anywhere] text-[#17161a]">
              {change.text}
            </span>
            <span class="block text-[11px] font-medium text-[#6f6d68]">
              {DoneBy.who(change.by || :system)} · {change.area} · {Localized.ago(change.at)}
            </span>
          </span>
        </li>
      </ol>
      <Components.action_button
        :if={@activity?}
        variant={:small}
        navigate={path(@socket, "/admin/dashboard/runtime/activity")}
        class="mt-2.5"
        data-testid="commerce-settings-changes-activity"
      >
        {gettext("Open the Activity")}
      </Components.action_button>
    </section>
    """
  end
end
