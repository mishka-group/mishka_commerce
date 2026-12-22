# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Overview.Index do
  @moduledoc """
  Commerce's first page, `/admin/dashboard/commerce`.

  On a site that is no store yet it is the CMS's install screen
  (`MishkaCmsCoreWeb.Live.Admin.Components.ExtensionInstallerPanel`), as the blog's first page is, and
  setting it up runs `MishkaCommerce.Provision`. A master on All stores is asked which site when the
  install has no store at all.

  On a store it is the overview. What it shows of a day with nothing to do is all there is for now:
  the numbers and the "Needs you" list join it with the pages they count. Its one line by now is that someone tries
  many discount codes (`MishkaCommerce.Offers.Guesses`), until the person reads their notification of it.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.overview")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Site
  alias MishkaCmsCoreWeb.Live.Admin.Components.ExtensionInstallerPanel
  alias MishkaCommerce.Offers.Guesses
  alias MishkaCommerce.{Permissions, Provision, Topics}
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaCommerceWeb.Shared.StoreName

  require Ash.Query

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket), do: Topics.subscribe("store", user.site_id)

    new_socket =
      socket
      |> assign(
        page_title: gettext("Store overview"),
        site_name: StoreName.of(user.site_id),
        settings?: settings?(user),
        guessed_at: Guesses.waiting(user)
      )
      |> ExtensionInstallerPanel.setup(
        app: :mishka_commerce,
        noun: gettext("shop"),
        manifest: Provision.manifest()
      )
      |> offer(user)
      |> gate()

    {:ok, new_socket}
  end

  defp settings?(user) do
    MishkaCmsCore.Settings.permitted?(%{permission: Permissions.names(:settings)}, user)
  end

  # The sites this person may set up here: their own, or for a master on All stores every active
  # one, asked only while no site is a store.
  defp offer(socket, %{site_id: nil} = master) do
    sites =
      case Ash.exists?(StoreProfile, action: :master_read, authorize?: false, actor: master) do
        true -> []
        false -> active_sites()
      end

    socket
    |> assign(offered: sites, may_provision?: sites != [])
    |> ExtensionInstallerPanel.start_on(sites |> List.first({nil, nil}) |> elem(1))
  end

  defp offer(socket, %{site_id: site_id} = user) do
    socket
    |> assign(offered: [], may_provision?: Provision.allowed?(user, site_id))
    |> ExtensionInstallerPanel.start_on(site_id)
  end

  defp active_sites do
    Site
    |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
    |> Ash.Query.filter(active == true)
    |> Ash.Query.select([:id, :name])
    |> Ash.Query.sort(name: :asc)
    |> Ash.read!()
    |> Enum.map(&{&1.name, &1.id})
  end

  defp gate(socket),
    do: assign(socket, :installer?, ExtensionInstallerPanel.showing_installer?(socket))

  @impl true
  def handle_event("extension_install", params, socket) do
    %{may_provision?: allowed?} = socket.assigns

    {:noreply,
     socket |> ExtensionInstallerPanel.install(asked(socket, params), allowed?) |> gate()}
  end

  def handle_event("extension_site", params, socket),
    do: {:noreply, socket |> ExtensionInstallerPanel.choose(asked(socket, params)) |> gate()}

  def handle_event("extension_open", _params, socket),
    do: {:noreply, socket |> ExtensionInstallerPanel.open() |> gate()}

  def handle_event("extension_skip", _params, socket),
    do: {:noreply, socket |> ExtensionInstallerPanel.close() |> gate()}

  # A site's admin sets up their own site whatever the form sent, and a master only one this page
  # offered.
  defp asked(%{assigns: %{current_user: %{site_id: site_id}}}, _params) when is_binary(site_id),
    do: site_id

  defp asked(%{assigns: %{offered: offered}}, %{"site_id" => asked}) when asked != "" do
    case List.keyfind(offered, asked, 1) do
      {_name, site_id} -> site_id
      nil -> :refused
    end
  end

  defp asked(_socket, _params), do: :none

  # The store was set up, or changed, on another page.
  @impl true
  def handle_info({:commerce, "store", _moment, _about}, socket),
    do: {:noreply, gate(socket)}

  def handle_info(_message, socket), do: {:noreply, socket}
end
