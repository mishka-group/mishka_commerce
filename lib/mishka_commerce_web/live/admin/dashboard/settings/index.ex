# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Settings.Index do
  @moduledoc """
  The settings of one store, `/admin/dashboard/commerce/settings`.

  The page is a shell: every section is a part of its place, `commerce:settings:sections`
  (`MishkaCommerce.Slot`), Commerce's own and a plugin's alike. A section says which column it is in, `area:
  "main"` (the default), `"side"`, or `"setup"` for a tile of "Set up elsewhere"
  (`MishkaCommerceWeb.Parts.Store.SetupTile`), and is a LiveComponent, or a function component with `render:`, given
  `id`, `part`, `record` and `context`, both of the last `%{site_id:, site_name:, actor:}`.

  The page itself keeps what is of the whole store: the band of a paused one, and pausing and opening it, which any
  section may ask for with the events `"pause_store"` and `"open_store"`.

  Settings are always one store's, so a master on All stores is asked which one first
  (`MishkaCommerce.Store.StorePick`), and the pick becomes the store they look at on every admin page.

  ## What a section may ask of the page

    * a form in a `MishkaCommerceWeb.Shared.FormWindow`: the page asks before it drops changes, and closes it
      once it is saved. It needs nothing else of the page;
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

  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCmsCore.Settings
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, PageParts, Windows}
  alias MishkaCommerce.{Events, Topics}
  alias MishkaCommerceWeb.{Components, UIAdapter}
  alias MishkaCommerceWeb.Shared.{FormWindow, Refusal, StorePick}
  alias MishkaGervaz.Toast

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket), do: Topics.subscribe(["store", "plugins"], user.site_id)

    new_socket =
      socket
      |> assign(
        page_title: gettext("Settings"),
        context: context(user),
        activity?: activity?(user)
      )
      |> sections()
      |> state()
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()

    {:ok, new_socket}
  end

  defp activity?(user),
    do: Settings.permitted?(%{permission: ["admin:dashboard:runtime:activity"]}, user)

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
    do: assign(socket, main: [], side: [], setup: [])

  defp sections(%{assigns: %{context: context}} = socket) do
    {:ok, %{page: page, kind: kind}} = Events.place(Events.settings_sections())
    areas = page |> PageParts.all(kind, context) |> Enum.group_by(&column/1)

    assign(socket,
      main: Map.get(areas, :main, []),
      side: Map.get(areas, :side, []),
      setup: Map.get(areas, :setup, [])
    )
  end

  defp column(%{area: "side"}), do: :side
  defp column(%{area: "setup"}), do: :setup
  defp column(_main), do: :main

  defp state(%{assigns: %{context: %{site_id: nil}}} = socket), do: assign(socket, :state, nil)

  defp state(%{assigns: %{context: %{site_id: site_id}}} = socket) do
    case MishkaCommerce.public_store_profile!(tenant: site_id, not_found_error?: false) do
      nil -> assign(socket, :state, nil)
      %{state: state} -> assign(socket, :state, state)
    end
  end

  @impl true
  def handle_event("pause_store", _params, socket) do
    %{site_name: name} = socket.assigns.context

    question = [
      title: gettext("Pause {$store}?", store: name),
      body:
        gettext("Visitors still see the products, and nobody can buy until you open it again."),
      tone: :warn,
      confirm_label: gettext("Pause the store")
    ]

    {:noreply, Ask.ask(socket, question, nil, "pause_store_now")}
  end

  def handle_event("pause_store_now", _params, socket) do
    sentence =
      gettext("{$store} is paused. Nobody can buy until you open it again.",
        store: socket.assigns.context.site_name
      )

    {:noreply, change(socket, &MishkaCommerce.pause_store/3, sentence)}
  end

  def handle_event("open_store", _params, socket) do
    sentence =
      gettext("{$store} is open. Buyers can order.", store: socket.assigns.context.site_name)

    {:noreply, change(socket, &MishkaCommerce.open_store/3, sentence)}
  end

  defp change(
         %{assigns: %{context: %{site_id: site_id, actor: actor}}} = socket,
         action,
         sentence
       )
       when is_binary(site_id) do
    scope = [tenant: site_id, actor: actor]

    with {:ok, profile} <- MishkaCommerce.store_profile(scope),
         {:ok, _changed} <- action.(profile, %{}, scope) do
      socket |> state() |> Toast.push(:ok, sentence)
    else
      {:error, error} -> socket |> state() |> Toast.push(:error, Refusal.sentence(error))
    end
  end

  defp change(socket, _action, _sentence), do: socket

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, "/admin/dashboard/commerce/settings")}

  def handle_info({:settings_window, :open, id}, socket),
    do: {:noreply, Windows.open(socket, id)}

  def handle_info({:settings_window, :open, id, :drawer}, socket),
    do: {:noreply, Windows.open(socket, id, :drawer)}

  def handle_info({:settings_window, :close, id}, socket),
    do: {:noreply, Windows.close(socket, id)}

  def handle_info({:commerce, "plugins", _moment, _about}, socket),
    do: {:noreply, sections(socket)}

  def handle_info({:commerce, "store", _moment, _about} = message, socket) do
    hand_on(message, socket)
    {:noreply, socket |> sections() |> state()}
  end

  def handle_info(message, socket) do
    hand_on(message, socket)
    {:noreply, socket}
  end

  defp hand_on(message, %{assigns: %{main: main, side: side, setup: setup}}) do
    Enum.each(main ++ side ++ setup, fn
      %{component: nil} -> :ok
      part -> send_update(part.component, id: section_id(part), heard: message)
    end)
  end

  defp section_id(%{key: key}), do: "commerce-settings-" <> String.replace(key, ~w(. _), "-")
end
