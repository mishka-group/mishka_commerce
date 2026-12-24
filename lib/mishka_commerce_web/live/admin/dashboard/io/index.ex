# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Io.Index do
  @moduledoc """
  What the person took out as a file and brought in from one, `/admin/dashboard/commerce/io` (#18), the newest first
  (`MishkaCommerce.Io.Fragments.RunTable`). Nobody sees the runs of another person.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.io")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCoreWeb.Live.Admin.LivePage
  alias MishkaCommerce.Io.Run
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Shared.LiveSwitch
  alias MishkaGervaz.Table.Web.Live

  @list "commerce-io-runs"

  @impl true
  def mount(_params, _session, socket) do
    new_socket =
      socket
      |> assign(page_title: gettext("Imports and exports"), list: @list, resource: Run)
      |> LiveSwitch.tables("io", &heard/1)

    {:ok, new_socket}
  end

  defp heard(socket) do
    send_update(Live, id: @list, gervaz_refresh: true)
    socket
  end

  @impl true
  def handle_params(_params, _uri, socket), do: {:noreply, socket}

  @impl true
  def handle_event(_event, _params, socket), do: {:noreply, socket}

  @impl true
  def handle_info({:commerce, "io", _moment, _about} = message, socket),
    do: {:noreply, LivePage.heard_row(socket, message, %{}, &heard/1)}

  def handle_info(_another, socket), do: {:noreply, socket}
end
