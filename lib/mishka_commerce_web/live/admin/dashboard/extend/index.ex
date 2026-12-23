# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Extend.Index do
  @moduledoc """
  The plugins of the shop, `/admin/dashboard/commerce/extend`.

    * **Installed plugins** (`MishkaCommerce.Extend.PluginRow`): every one of the registry of mishka_installer, what it adds, and
      a switch for the store. A master on All stores has one for each store.
    * **Health**: what the plugins were asked and told in thirty days, what failed and how long it took
      (`MishkaCommerce.Extend.Health`).
    * **Where plugins plug in**: the places of the pages, the lists and the moments of the server, with who is there.

  A package is added to the site by who runs it, in its `mix.exs`: the page says how and does nothing itself. A plugin adds a card
  of its own at `commerce:extend:cards`.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.extend")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.{Localized, Settings}
  alias MishkaCommerce.{Events, Topics}
  alias MishkaCommerce.Extend.PluginRow
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.{Components, SidebarMenu, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Extend.{HealthCard, PluginLine, PluginWords, PointsMap, Turning}
  alias MishkaCommerceWeb.Shared.{Paced, Pages, StoreName}
  alias MishkaCommerceWeb.UIAdapter.SearchBox
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @table "commerce-extend-plugins"
  @first 10
  @more 20
  @moments 12

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket), do: Topics.subscribe(["plugins"], user.site_id)

    new_socket =
      socket
      |> assign(
        page_title: gettext("Extend"),
        site_id: user.site_id,
        site_name: StoreName.of(user.site_id),
        table: @table,
        only: "all",
        slots: "filled",
        sought: "",
        most: @first
      )
      |> read()
      |> Toast.attach()
      |> Paced.attach(&refresh/1)

    {:ok, new_socket}
  end

  defp read(socket) do
    plugins = MishkaCommerce.plugins!(Reader.opts(socket.assigns.current_user))
    assign(socket, plugins: plugins, points: PointsMap.all(plugins))
  end

  defp refresh(socket) do
    send_update(Table, id: @table, gervaz_refresh: true)
    read(socket)
  end

  @impl true
  def handle_event("only", %{"option" => only}, socket) when only in ~w(all on off failing),
    do: {:noreply, assign(socket, :only, only)}

  def handle_event("slots", %{"option" => show}, socket) when show in ~w(filled empty all),
    do: {:noreply, assign(socket, slots: show, most: @first)}

  def handle_event("slots_search", %{"text" => text}, socket) when is_binary(text),
    do: {:noreply, assign(socket, sought: String.slice(text, 0, 100), most: @first)}

  def handle_event("slots_more", _params, socket),
    do: {:noreply, update(socket, :most, &(&1 + @more))}

  def handle_event("commerce_part", %{"key" => key} = params, socket),
    do: {:noreply, Slots.handle(Events.extend_cards(), key, socket, params)}

  @impl true
  def handle_info(
        {:row_action, "plugin_switch", %{"id" => id, "site_id" => site_id, "on" => on?}},
        socket
      ),
      do: {:noreply, Turning.turn(socket, id, site_id, on? == true, &refresh/1)}

  def handle_info({:toast_undo, {:plugin, id, site_id, on?}}, socket),
    do: {:noreply, Turning.turn(socket, id, site_id, on?, &refresh/1)}

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp may_develop?(user),
    do: Settings.permitted?(%{permission: SidebarMenu.permissions("commerce.developers")}, user)

  defp on(plugins), do: Enum.count(plugins, &PluginRow.on_somewhere?/1)

  defp said(%{plugins: []}), do: gettext("Everything the shop has on top of its core.")

  defp said(%{site_id: nil, plugins: plugins}) do
    gettext(
      "{$plugins} on top of the core. Each is installed once, and each store turns it on for itself.",
      plugins: PluginWords.plugins(length(plugins))
    )
  end

  defp said(%{site_name: store, plugins: plugins}) do
    gettext("What {$store} adds on top of the core: {$on} of {$plugins} on.",
      store: store,
      on: Localized.number(on(plugins)),
      plugins: PluginWords.plugins(length(plugins))
    )
  end

  defp stats(%{plugins: plugins, points: points, site_id: site_id}) do
    runs = Enum.sum_by(plugins, & &1.health.runs)
    failed = Enum.sum_by(plugins, & &1.health.failed)
    slots = PointsMap.slots(points, "all", "")

    [
      %{
        label: gettext("Plugins installed"),
        value: Localized.number(length(plugins)),
        note: gettext("in this install"),
        icon: "puzzle",
        testid: "commerce-extend-stat-installed"
      },
      %{
        label: if(site_id, do: gettext("On in this store"), else: gettext("On in a store")),
        value: Localized.number(on(plugins)),
        note: off_note(length(plugins) - on(plugins)),
        icon: "check",
        tone: :ok,
        testid: "commerce-extend-stat-on"
      },
      %{
        label: gettext("Failed runs, 30 days"),
        value: Localized.number(failed),
        note: PluginWords.failed_of(%{failed: failed, runs: runs}),
        icon: "warn",
        tone: if(failed > 0, do: :bad, else: :ok),
        testid: "commerce-extend-stat-failed"
      },
      %{
        label: gettext("Places filled"),
        value: Localized.number(Enum.count(slots, &(&1.by != []))),
        note: gettext("of {$count} open to plugins", count: Localized.number(length(slots))),
        icon: "layout",
        tone: :mute,
        testid: "commerce-extend-stat-places"
      }
    ]
  end

  defp off_note(0), do: gettext("every one is on")
  defp off_note(count), do: gettext("{$plugins} off", plugins: PluginWords.plugins(count))

  defp only_options(plugins) do
    [
      %{value: "all", label: gettext("All"), count: length(plugins)},
      %{value: "on", label: gettext("On"), count: on(plugins)},
      %{value: "off", label: gettext("Off"), count: length(plugins) - on(plugins)},
      %{value: "failing", label: gettext("Look at it")}
    ]
  end

  defp slot_options do
    [
      %{value: "filled", label: gettext("Filled")},
      %{value: "empty", label: gettext("Empty")},
      %{value: "all", label: gettext("All")}
    ]
  end

  defp shown(assigns), do: PointsMap.slots(assigns.points, assigns.slots, assigns.sought)

  defp groups(shown, most) do
    shown
    |> Enum.take(most)
    |> Enum.group_by(& &1.group)
    |> Enum.sort_by(fn {name, points} -> {-length(points), name} end)
  end

  defp moments(points), do: points |> PointsMap.moments() |> Enum.take(@moments)
end
