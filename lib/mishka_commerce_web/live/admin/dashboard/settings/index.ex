# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Settings.Index do
  @moduledoc """
  The settings of one store, `/admin/dashboard/commerce/settings`.

  The page is a shell: every section is a part of its place, `commerce:settings:sections`
  (`MishkaCommerce.Slot`), Commerce's own and a plugin's alike. A section says which column it is in, `area:
  "main"` (the default) or `"side"`, and is a LiveComponent given `id`, `part`, `record` and
  `context`, both of the last `%{site_id:, site_name:, actor:}`.

  Settings are always one store's, so a master on All stores is asked which one first
  (`MishkaCommerce.Store.StorePick`), and the pick becomes the store they look at on every admin page.

  ## What a section may ask of the page

    * `{:settings_window, :open | :close, id}` and `{:settings_window, :open, id, :drawer}`: its own
      window or drawer (`MishkaCmsCoreWeb.Live.Admin.Windows`), which asks before it drops changes.

  What the page hears and does not handle, it hands to every section as `update(%{heard: message},
  socket)`: a gervaz form's `{:form_saved, mode, record}` and `{:form_cancelled, resource}`, and the
  store's own news (`{:commerce, "store", moment, _}`, `MishkaCommerce.Topics`).
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.settings")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, PageParts, Windows}
  alias MishkaCmsCoreWeb.UIAdapters.Admin, as: AdminUI
  alias MishkaCommerce.{Events, Topics}
  alias MishkaGervaz.Toast

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket), do: Topics.subscribe(["store", "plugins"], user.site_id)

    new_socket =
      socket
      |> assign(page_title: gettext("Settings"), context: context(user))
      |> sections()
      |> Ask.attach()
      |> Windows.attach()
      |> Toast.attach()

    {:ok, new_socket}
  end

  defp context(%{site_id: nil} = master), do: %{site_id: nil, site_name: nil, actor: master}

  defp context(%{site_id: site_id} = user) do
    name =
      case SiteState.get(site_id) do
        {:ok, %{name: name}} -> name
        {:error, :not_found} -> gettext("this store")
      end

    %{site_id: site_id, site_name: name, actor: user}
  end

  defp sections(%{assigns: %{context: %{site_id: nil}}} = socket),
    do: assign(socket, main: [], side: [])

  defp sections(%{assigns: %{context: context}} = socket) do
    {:ok, %{page: page, kind: kind}} = Events.place(Events.settings_sections())
    {side, main} = page |> PageParts.all(kind, context) |> Enum.split_with(&(&1.area == "side"))

    assign(socket, main: main, side: side)
  end

  @impl true
  def handle_info({:store_picked, site_id}, socket) do
    case AdminSite.keep(socket.assigns.current_user, site_id) do
      :ok ->
        {:noreply, push_navigate(socket, to: path(socket, "/admin/dashboard/commerce/settings"))}

      {:error, :refused} ->
        {:noreply, Toast.push(socket, :error, gettext("That store cannot be opened."))}
    end
  end

  def handle_info({:settings_window, :open, id}, socket),
    do: {:noreply, Windows.open(socket, id)}

  def handle_info({:settings_window, :open, id, :drawer}, socket),
    do: {:noreply, Windows.open(socket, id, :drawer)}

  def handle_info({:settings_window, :close, id}, socket),
    do: {:noreply, Windows.close(socket, id)}

  def handle_info({:commerce, "plugins", _moment, _about}, socket),
    do: {:noreply, sections(socket)}

  def handle_info(message, socket) do
    %{main: main, side: side} = socket.assigns

    Enum.each(main ++ side, fn
      %{component: nil} -> :ok
      part -> send_update(part.component, id: section_id(part), heard: message)
    end)

    {:noreply, socket}
  end

  defp section_id(%{key: key}), do: "commerce-settings-" <> String.replace(key, ~w(. _), "-")
end
