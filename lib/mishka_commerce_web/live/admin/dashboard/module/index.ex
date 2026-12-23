# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Module.Index do
  @moduledoc """
  One plugin, `/admin/dashboard/commerce/extend/:id`: what it is and adds, where it joins, its settings, its runs and its errors.

  Its settings are a form made from the guarded_struct it named (`MishkaCommerce.Extend.PluginSettings`), one for each store.
  A saved secret is never shown. A master who looks at All stores picks a store for them, and turns the plugin on store by store.

  A plugin adds a card of its own at `commerce:module:side`.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.module")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, RecordPage}
  alias MishkaCommerce.{Events, Topics}
  alias MishkaCommerce.Extend.{PluginRow, PluginSettings, Points}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.{Components, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Extend.{HealthCard, PluginWords, Turning}
  alias MishkaCommerceWeb.Shared.{Paced, StoreName, StorePick}
  alias MishkaGervaz.Form.Web.Live, as: Form
  alias MishkaGervaz.Toast

  @impl true
  def mount(%{"id" => id}, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket), do: Topics.subscribe(["plugins"], user.site_id)

    new_socket =
      socket
      |> assign(id: id, site_id: user.site_id, site_name: StoreName.of(user.site_id), round: 0)
      |> read()
      |> read_settings()
      |> Ask.attach()
      |> Toast.attach()
      |> Paced.attach(&read/1)

    {:ok, new_socket}
  end

  defp read(%{assigns: %{id: id, current_user: user}} = socket) do
    plugin = Enum.find(MishkaCommerce.plugins!(Reader.opts(user)), &(&1.id == id))

    assign(socket,
      plugin: plugin,
      page_title: (plugin && plugin.name) || gettext("One plugin"),
      stores: stores(user, id)
    )
  end

  defp stores(user, id) do
    if AdminSite.master?(user) do
      everywhere = [actor: %{user | site_id: nil}]

      case Enum.find(MishkaCommerce.plugins!(everywhere), &(&1.id == id)) do
        nil -> []
        plugin -> PluginWords.switches(plugin)
      end
    else
      []
    end
  end

  defp read_settings(
         %{assigns: %{plugin: %{settings: struct, id: id}, site_id: site_id}} = socket
       )
       when not is_nil(struct) and is_binary(site_id) do
    settings = MishkaCommerce.plugin_settings!(id, Reader.opts(socket.assigns.current_user))
    assign(socket, :settings_id, settings && settings.id)
  end

  defp read_settings(socket), do: assign(socket, :settings_id, nil)

  @impl true
  def handle_event("switch", %{"site" => site_id, "on" => on}, socket),
    do: {:noreply, Turning.turn(socket, socket.assigns.id, site_id, on == "true", &read/1)}

  def handle_event("everywhere_off", _params, %{assigns: %{plugin: plugin}} = socket) do
    question = [
      title: gettext("Turn {$plugin} off in every store?", plugin: plugin.name),
      body:
        gettext(
          "Its parts are gone from every store at once. It stays installed, and each store keeps its settings."
        ),
      tone: :danger,
      confirm_label: gettext("Turn off")
    ]

    {:noreply, Ask.ask(socket, question, nil, "everywhere_off_now")}
  end

  def handle_event("everywhere_off_now", _params, %{assigns: %{stores: stores}} = socket) do
    new_socket =
      for(%{on: true, site_id: site_id} <- stores, do: site_id)
      |> Enum.reduce(socket, &Turning.turn(&2, &2.assigns.id, &1, false, fn same -> same end))
      |> read()

    {:noreply, new_socket}
  end

  def handle_event("commerce_part", %{"key" => key} = params, socket),
    do: {:noreply, Slots.handle(Events.module_side(), key, socket, params)}

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, PluginWords.path(socket.assigns.id))}

  def handle_info({:toast_undo, {:plugin, id, site_id, on?}}, socket),
    do: {:noreply, Turning.turn(socket, id, site_id, on?, &read/1)}

  def handle_info({:form_saved, _mode, %PluginSettings{}}, socket) do
    new_socket =
      socket
      |> update(:round, &(&1 + 1))
      |> read_settings()
      |> Toast.push(:ok, gettext("The settings are saved."))

    {:noreply, new_socket}
  end

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp here(%{stores: [store]}), do: store
  defp here(_all_stores), do: nil

  defp sub(%{plugin: plugin, site_id: nil}) do
    gettext("Installed once. It joins at {$places}.", places: PluginWords.joins(plugin))
  end

  defp sub(%{plugin: plugin, site_name: store}) do
    said = [store: store, places: PluginWords.joins(plugin)]

    if PluginRow.on_somewhere?(plugin),
      do: gettext("On in {$store}. It joins at {$places}.", said),
      else: gettext("Installed, and off in {$store}. It joins at {$places}.", said)
  end

  defp stats(%{plugin: %{health: health} = plugin}) do
    [
      %{
        label: gettext("Runs in 30 days"),
        value: Localized.number(health.runs),
        note: last(health),
        icon: "pulse",
        testid: "commerce-module-stat-runs"
      },
      %{
        label: gettext("Errors"),
        value: Localized.number(health.failed),
        note:
          if(health.runs > 0,
            do: gettext("{$part} of the runs", part: PluginWords.share(health.share)),
            else: gettext("no run to fail")
          ),
        icon: "warn",
        tone: if(health.failed > 0, do: :bad, else: :ok),
        testid: "commerce-module-stat-errors"
      },
      %{
        label: gettext("Average time of a run"),
        value: PluginWords.took(health.took_ms),
        note:
          if(health.checkout_ms,
            do: gettext("{$time} at the checkout", time: PluginWords.took(health.checkout_ms)),
            else: gettext("none of it at the checkout")
          ),
        icon: "clock",
        tone: :mute,
        testid: "commerce-module-stat-time"
      },
      %{
        label: gettext("Plugs in at"),
        value: Localized.number(PluginWords.count(plugin.parts)),
        note: PluginWords.joins(plugin),
        icon: "puzzle",
        testid: "commerce-module-stat-joins"
      }
    ]
  end

  defp last(%{last_at: nil}), do: gettext("nothing ran yet")
  defp last(%{last_at: at}), do: gettext("the last one {$when}", when: Localized.ago(at))

  defp places(%{parts: parts}), do: Enum.filter(parts, &(&1.sort in [:place, :list]))
  defp moments(%{parts: parts}), do: Enum.filter(parts, &(&1.sort in [:question, :notice]))

  defp package("app:" <> package), do: package

  defp package(id), do: id
end
