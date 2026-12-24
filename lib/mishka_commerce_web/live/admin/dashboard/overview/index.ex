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

  On a store with no order yet it says what to do before the first one (`MishkaCommerceWeb.Parts.Overview.FirstSteps`), beside
  what waits for the person. From then on it is a board of cards each person arranges for themselves
  (`MishkaCmsCore.Dashboard.Board`), all of them in `MishkaCommerceWeb.Parts.Overview.Cards`: which there are, who may see each,
  and what makes it old. `?lens=` is the view of it and `?range=` the days of its chart.

  A change of the store reads the cards it touches again, at most once in five seconds. At each full hour every card is
  read, as the hour and at midnight the day are other ones.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.overview")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Dashboard.Board
  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.Components.ExtensionInstallerPanel
  alias MishkaCmsCoreWeb.Live.Admin.{LivePage, Windows}
  alias MishkaCommerce.{Amount, Permissions, Provision}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Numbers.Cards, as: Reads
  alias MishkaCommerce.Store.GoalForm
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Overview.{Cards, FirstSteps, Today}
  alias MishkaCommerceWeb.Shared.{FormWindow, LiveSwitch, StoreName}
  alias MishkaGervaz.Toast

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket), do: await_hour()

    new_socket =
      socket
      |> assign(
        page_title: gettext("Store overview"),
        site_name: StoreName.of(user.site_id),
        settings?: may?(user, :settings),
        makes?: may?(user, :order_place),
        profile_id: nil,
        steps: nil,
        stage: nil
      )
      |> ExtensionInstallerPanel.setup(
        app: :mishka_commerce,
        noun: gettext("shop"),
        manifest: Provision.manifest()
      )
      |> offer(user)
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> LiveSwitch.follow(["store" | Cards.areas()] |> Enum.uniq())
      |> Cards.attach()
      |> stand()

    {:ok, new_socket}
  end

  defp await_hour do
    now = DateTime.utc_now()

    Process.send_after(
      self(),
      :commerce_hour,
      :timer.seconds(3601 - now.minute * 60 - now.second)
    )
  end

  defp stand(socket) do
    installer? = ExtensionInstallerPanel.showing_installer?(socket)
    steps = if !installer?, do: Reads.first_steps(socket.assigns.current_user)
    stage = stage(installer?, steps)

    socket
    |> assign(installer?: installer?, steps: steps, stage: stage, profile_id: profile_id(socket))
    |> update(:board, &Cards.seat(&1, stage))
  end

  defp stage(true, _steps), do: :install
  defp stage(false, nil), do: :numbers
  defp stage(false, _steps), do: :start

  defp profile_id(%{assigns: %{settings?: true, current_user: %{site_id: "" <> _one} = user}}) do
    case MishkaCommerce.store_profile(Reader.opts(user)) do
      {:ok, %{id: id}} -> id
      _no_store -> nil
    end
  end

  defp profile_id(_socket), do: nil

  defp gate(%{assigns: %{stage: before}} = socket) do
    stood = stand(socket)
    %{stage: stage, board: board} = stood.assigns
    if stage == before, do: stood, else: Board.put_context(stood, board.context)
  end

  defp may?(user, what),
    do: MishkaCmsCore.Settings.permitted?(%{permission: Permissions.names(what)}, user)

  # The sites this person may set up here: their own, or for a master on All stores every active
  # one, asked only while no site is a store.
  defp offer(socket, %{site_id: nil} = master) do
    sites = Provision.offered(master)

    socket
    |> assign(offered: sites, may_provision?: sites != [])
    |> ExtensionInstallerPanel.start_on(sites |> List.first({nil, nil}) |> elem(1))
  end

  defp offer(socket, %{site_id: site_id} = user) do
    socket
    |> assign(offered: [], may_provision?: Provision.allowed?(user, site_id))
    |> ExtensionInstallerPanel.start_on(site_id)
  end

  @impl true
  def handle_event("commerce_card_again", %{"id" => id}, socket) when is_binary(id) do
    Cards.again(id)
    {:noreply, socket}
  end

  def handle_event("extension_install", params, socket) do
    %{may_provision?: allowed?} = socket.assigns

    new_socket =
      socket |> ExtensionInstallerPanel.install(asked(socket, params), allowed?) |> gate()

    {:noreply, new_socket}
  end

  def handle_event("extension_site", params, socket) do
    new_socket = socket |> ExtensionInstallerPanel.choose(asked(socket, params)) |> gate()
    {:noreply, new_socket}
  end

  def handle_event("extension_open", _params, socket) do
    new_socket = socket |> ExtensionInstallerPanel.open() |> gate()
    {:noreply, new_socket}
  end

  def handle_event("extension_skip", _params, socket) do
    new_socket = socket |> ExtensionInstallerPanel.close() |> gate()
    {:noreply, new_socket}
  end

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

  @impl true
  def handle_info({:commerce, area, _moment, _about} = message, socket) do
    new_socket =
      if LivePage.held(socket),
        do: LivePage.heard_row(socket, message, %{}, &all_told/1),
        else: LivePage.soon(socket, &told(&1, area))

    {:noreply, new_socket}
  end

  def handle_info(:commerce_hour, socket) do
    await_hour()
    if LivePage.held(socket), do: {:noreply, socket}, else: {:noreply, all_told(socket)}
  end

  def handle_info({:commerce_overview_range, span}, %{assigns: %{board: board}} = socket),
    do: {:noreply, push_patch(socket, to: Cards.path(board, span))}

  def handle_info({:form_saved, _mode, %{goal: goal}}, socket) do
    words =
      gettext("The goal for {$month} is {$amount} now.",
        month: Localized.date(Date.utc_today(), :yMMMM),
        amount: Amount.words(goal)
      )

    Cards.told("store")
    {:noreply, Toast.push(socket, :ok, words)}
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  defp told(socket, "plugins"), do: all_told(socket)

  defp told(%{assigns: %{stage: :numbers}} = socket, area) do
    Cards.told(area)
    socket
  end

  defp told(socket, area) do
    Cards.told(area)
    gate(socket)
  end

  defp all_told(%{assigns: %{stage: :numbers, board: board, current_user: user}} = socket) do
    fresh = Cards.here(board, user)

    if Enum.map(fresh.all, & &1.id) == Enum.map(board.all, & &1.id) do
      for {id, _data} <- board.data, do: Cards.again(id)
      socket
    else
      socket |> assign(:board, fresh) |> Board.put_context(board.context)
    end
  end

  defp all_told(socket), do: gate(socket)
end
