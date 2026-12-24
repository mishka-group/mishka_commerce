# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.PaymentProvider.Index do
  @moduledoc """
  One payment provider of one store, `/admin/dashboard/commerce/payments/:id`: its keys and its mode, what it tells the
  store, its ways to pay, what it costs and what it can do.

    * A saved key is never drawn. The page says which ones are saved, and a new one is typed into an empty box
      (`MishkaCommerce.Pay.Fragments.ConnectionForm`).
    * What is still missing stands on top in words a seller can act on (`MishkaCommerce.Pay.Setup.missing/1`).
    * "Check the connection" asks the provider whether the keys work and whether it knows the store's address. It runs
      away from the page, and calls nobody until it is pressed.
    * Test mode and live mode are two sets of keys. The mode is in the header, in the switch and in a striped line, and
      going live is asked first.

  A provider this install does not have, and one the store never had, is the same "not here".

  ## Places

    * `commerce:provider:side` - a card of the narrow column, given the row of the provider as its record

  A way to pay of a plugin (`commerce:provider:methods`) stands among the others by being on.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.payment_provider")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, RecordPage, Windows}
  alias MishkaCommerce.{Amount, Events, Settings, Topics}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Pay.{Connection, HeardRow, Keys, Report, Setup, Way, WayInfo, WayRow}
  alias MishkaCommerce.Plugin.PayWay
  alias MishkaCommerceWeb.{Components, Design, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Pay.{Asked, Can, ConnectWords, ProviderEntry, Words}
  alias MishkaCommerceWeb.Shared.{FormWindow, Paced, Refusal, StoreHost, StoreName, StorePick}
  alias MishkaGervaz.Messages
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast
  alias MishkaPay.Provider

  @path "/admin/dashboard/commerce/payments"
  @windows %{
    connect: "commerce-provider-connect",
    keys: "commerce-provider-keys",
    text: "commerce-provider-text"
  }
  @tables %{ways: "commerce-provider-ways", heard: "commerce-provider-heard"}
  @most_stores 50
  @modes %{"test" => :test, "live" => :live}

  @impl true
  def mount(%{"id" => id}, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket), do: Topics.subscribe(["payments", "plugins", "store"], user.site_id)

    new_socket =
      socket
      |> assign(
        page_title: gettext("Payments"),
        id: id,
        site_id: user.site_id,
        site_name: StoreName.of(user.site_id),
        host: StoreHost.of(user.site_id),
        windows: @windows,
        tables: @tables,
        told: nil,
        checked: nil,
        checking?: false
      )
      |> read()
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> Paced.attach(&refresh/1)

    {:ok, new_socket}
  end

  defp read(%{assigns: %{site_id: nil}} = socket),
    do: assign(socket, provider: nil, store?: false)

  defp read(%{assigns: %{site_id: site_id, id: id}} = socket) do
    case MishkaCommerce.public_store_profile(tenant: site_id, not_found_error?: false) do
      {:ok, %{currency: _currency}} ->
        scope = Reader.opts(socket.assigns.current_user)
        report = MishkaCommerce.payment_report!(scope)
        rows = MishkaCommerce.pay_provider_rows!([context: Report.known(report)] ++ scope)
        read(socket, Enum.find(rows, &(&1.id == id)), report)

      _no_store ->
        assign(socket, provider: nil, store?: false)
    end
  end

  defp read(socket, nil, _report), do: assign(socket, provider: nil, store?: true)

  defp read(%{assigns: %{id: id} = assigns} = socket, provider, report) do
    scope = Reader.opts(socket.assigns.current_user)
    connection = MishkaCommerce.pay_connection!(id, scope)

    assign(socket,
      page_title: provider.name,
      store?: true,
      currency: report.currency,
      provider: provider,
      connection: connection,
      needs_keys?: Keys.needed?(id),
      hears?: match?({:ok, _provider}, Provider.capable(id, :webhook)),
      missing: Setup.missing(connection),
      sums: provider.sums,
      all: Report.sums(report),
      address: address(assigns, connection),
      told: told(scope, connection, provider),
      heard: heard(socket),
      used_by: used_by(assigns.current_user, id)
    )
  end

  defp address(%{host: host, id: id, site_id: site_id}, %{mode: mode}) when is_binary(host),
    do: ConnectWords.address(host, id, site_id, mode)

  defp address(_no_host, _connection), do: nil

  defp told(scope, %{} = connection, %{by_hand: true, id: id}) do
    way = scope |> MishkaCommerce.pay_ways!() |> Enum.find(&(&1.provider == id))

    with %{} <- way, %{} = info <- WayInfo.of(way, connection) do
      %{id: way.id, text: info.buyer_text}
    else
      _none -> nil
    end
  end

  defp told(_scope, _connection, _by_a_provider), do: nil

  defp heard(%{assigns: %{site_id: site_id, id: id, current_user: actor}}) do
    refused = MishkaCommerce.latest_pay_rejections!(site_id, id, actor: actor)
    kept = MishkaCommerce.latest_pay_events!(site_id, id, actor: actor)

    cond do
      Enum.any?(kept, &(&1.status == :failed)) -> {:bad, gettext("Some did not work")}
      refused != [] -> {:warn, gettext("Some were refused")}
      kept == [] -> {:mute, gettext("Nothing yet")}
      true -> {:ok, gettext("All answered")}
    end
  end

  defp used_by(actor, id) do
    if AdminSite.master?(actor) do
      everywhere = %{actor | site_id: nil}

      connections =
        MishkaCommerce.pay_connections_of_every_store!(
          query: [filter: [provider: id], limit: @most_stores],
          actor: everywhere
        )

      looks = connections |> Enum.map(& &1.site_id) |> looks(everywhere)

      connections
      |> Enum.map(fn %{site_id: site_id} = connection ->
        name = StoreName.of(site_id)
        %{id: site_id, name: name, look: looks[site_id], state: Setup.state(connection)}
      end)
      |> Localized.sort_by(& &1.name)
    end
  end

  defp looks(site_ids, actor) do
    [query: [filter: [site_id: [in: site_ids]]], load: :look, actor: actor]
    |> MishkaCommerce.store_profiles_of_every_store!()
    |> Map.new(&{&1.site_id, &1.look})
  end

  @impl true
  def handle_event("connect", _params, socket), do: {:noreply, connect(socket, socket.assigns)}

  def handle_event("mode", %{"option" => mode}, socket) when is_map_key(@modes, mode),
    do: {:noreply, to_mode(socket, @modes[mode], socket.assigns.connection)}

  def handle_event("live_now", _params, socket), do: {:noreply, set_mode(socket, :live)}

  def handle_event("disconnect", _params, socket),
    do: {:noreply, Ask.ask(socket, disconnecting(socket.assigns), nil, "disconnect_now")}

  def handle_event("disconnect_now", _params, socket) do
    said = gettext("In {$store}, {$provider} is disconnected now.", names(socket.assigns))
    {:noreply, change(socket, &MishkaCommerce.disconnect_provider/2, said)}
  end

  def handle_event("check", _params, %{assigns: %{checking?: true}} = socket),
    do: {:noreply, socket}

  def handle_event("check", _params, %{assigns: %{connection: %{state: :on}}} = socket) do
    %{site_id: site_id, address: address, connection: connection} = socket.assigns

    new_socket =
      socket
      |> assign(checking?: true, checked: nil)
      |> Messages.start_async(:check, fn -> Setup.check(site_id, connection, address || "") end)

    {:noreply, new_socket}
  end

  def handle_event("check", _params, socket), do: {:noreply, socket}

  def handle_event("commerce_part", %{"key" => key} = params, socket),
    do: {:noreply, Slots.handle(Events.provider_side(), key, socket, params)}

  @impl true
  def handle_async(:check, {:ok, checked}, socket),
    do: {:noreply, assign(socket, checking?: false, checked: checked)}

  def handle_async(:check, {:exit, _reason}, socket) do
    new_socket =
      socket
      |> assign(checking?: false, checked: nil)
      |> Toast.push(:error, gettext("The check did not finish. Try again in a minute."))

    {:noreply, new_socket}
  end

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, @path <> "/" <> socket.assigns.id)}

  def handle_info({:row_action, "way_switch", %{"id" => id, "on" => on?}}, socket),
    do: {:noreply, Asked.offer(socket, id, on? == true, &refresh/1)}

  def handle_info({:toast_undo, {:pay, change}}, socket),
    do: {:noreply, Asked.take_back(socket, change, &refresh/1)}

  def handle_info({:form_saved, :create, %Connection{} = connection}, socket) do
    said = Asked.connected(connection, socket.assigns.site_name)
    new_socket = socket |> refresh() |> Toast.push(:ok, said)
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :update, %Connection{}}, socket) do
    said = gettext("The keys are saved. Check the connection to see that they work.")
    new_socket = socket |> assign(:checked, nil) |> refresh() |> Toast.push(:ok, said)
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :update, %Way{}}, socket) do
    said = gettext("The text is saved. New orders show it.")
    new_socket = socket |> refresh() |> Toast.push(:ok, said)
    {:noreply, new_socket}
  end

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp connect(socket, %{connection: %{state: :off}, id: id}),
    do: Asked.reconnect(socket, id, &refresh/1)

  defp connect(socket, %{connection: nil}), do: FormWindow.show(socket, @windows.connect)
  defp connect(socket, _connected), do: socket

  defp to_mode(socket, mode, %{mode: mode}), do: socket

  defp to_mode(socket, :live, %{}) do
    question = [
      title: gettext("Take real money through {$provider}?", names(socket.assigns)),
      body:
        gettext(
          "The checkout of {$store} uses the live keys from now on, and buyers pay with real money. A payment that was begun in test mode stays a test.",
          names(socket.assigns)
        ),
      confirm_label: gettext("Go live")
    ]

    Ask.ask(socket, question, nil, "live_now")
  end

  defp to_mode(socket, :test, %{}), do: set_mode(socket, :test)
  defp to_mode(socket, _mode, nil), do: socket

  defp set_mode(socket, mode) do
    said =
      case mode do
        :live -> gettext("{$provider} is live. Real payments are taken.", names(socket.assigns))
        :test -> in_test(socket.assigns)
      end

    socket
    |> assign(:checked, nil)
    |> change(&MishkaCommerce.set_provider_mode(&1, mode, &2), said)
  end

  defp in_test(%{site_id: site_id} = assigns) do
    if Settings.get("commerce.pay.test_banner", site_id),
      do: gettext("{$provider} is in test mode. The shop shows a banner.", names(assigns)),
      else: gettext("{$provider} is in test mode.", names(assigns))
  end

  defp change(%{assigns: %{id: id}} = socket, fun, said) do
    with {:ok, %{} = connection} <-
           MishkaCommerce.pay_connection(id, Reader.opts(socket.assigns.current_user)),
         {:ok, _changed} <- fun.(connection, Reader.opts(socket.assigns.current_user)) do
      socket |> refresh() |> Toast.push(:ok, said)
    else
      {:ok, nil} -> refresh(socket)
      {:error, error} -> socket |> refresh() |> Toast.push(:error, Refusal.sentence(error))
    end
  end

  defp refresh(socket) do
    new_socket = read(socket)
    if new_socket.assigns.provider, do: Enum.each(@tables, &again/1)
    new_socket
  end

  defp again({_name, id}), do: send_update(Table, id: id, gervaz_refresh: true)

  defp names(%{provider: %{name: name}, site_name: store}), do: [provider: name, store: store]

  defp disconnecting(%{provider: provider} = assigns) do
    scope = Reader.opts(assigns.current_user)
    rows = MishkaCommerce.pay_way_rows!(%{provider: provider.id}, scope)
    count = Asked.offered_count(rows)

    ways =
      gettext(
        ".input {$count :number}\n.match $count\n0 {{No way to pay of it is offered now.}}\none {{{$count} way to pay leaves the checkout of this store.}}\n* {{{$count} ways to pay leave the checkout of this store.}}",
        count: count
      )

    [
      title: gettext("Disconnect {$provider} from {$store}?", names(assigns)),
      body: Enum.join([ways, share_said(provider), stays()], " "),
      tone: :danger,
      confirm_label: gettext("Disconnect")
    ]
  end

  defp share_said(%{share: share}) when is_float(share) and share > 0,
    do:
      gettext("{$part} of the money of the store came through it in 30 days.",
        part: Words.percent(share)
      )

  defp share_said(_none), do: ""

  defp stays,
    do:
      gettext(
        "Orders that are paid stay as they are, and money can still be given back. The keys are kept, so you can connect it again."
      )

  defp off?(%{state: state}), do: state in [:not_connected, :broken]

  defp off_title(%{provider: %{state: :broken}} = assigns),
    do: gettext("{$provider} is disconnected from {$store}", names(assigns))

  defp off_title(assigns),
    do: gettext("{$provider} is not connected for {$store}", names(assigns))

  defp off_said(%{provider: %{state: :broken}}),
    do:
      gettext(
        "It takes no new payments and its ways to pay are off. Paid orders stay as they are, and their money can still be given back."
      )

  defp off_said(_never),
    do: gettext("Buyers of this store do not see it. Another store that uses it is not touched.")

  defp sub(%{provider: provider, connection: connection}) do
    [
      ProviderEntry.ways(provider.id, provider.site_id),
      since(connection),
      gettext("a plugin of Mishka Pay")
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" · ")
  end

  defp since(%{state: :on, connected_at: at}),
    do: gettext("connected on {$date}", date: Localized.date(at))

  defp since(_not_on), do: nil

  defp stats(%{provider: provider, sums: sums, all: all}) do
    [
      %{
        label: gettext("Of the money of the store"),
        value: ProviderEntry.of_the_money(provider),
        note: gettext("{$amount} in 30 days", amount: Amount.words(sums.paid)),
        icon: PayWay.look(provider.id).icon,
        testid: "commerce-provider-stat-share"
      },
      %{
        label: gettext("Payments, 30 days"),
        value: Localized.number(sums.through),
        note: through(provider, sums),
        icon: "check",
        tone: :ok,
        testid: "commerce-provider-stat-payments"
      },
      %{
        label: gettext("Fees, 30 days"),
        value: Amount.words(sums.fees),
        note: fees_note(provider, sums, all),
        icon: "percent",
        tone: :mute,
        testid: "commerce-provider-stat-fees"
      },
      %{
        label: gettext("Given back, 30 days"),
        value: Amount.words(sums.back),
        note: sums.back |> Report.share(sums.paid) |> back_note(),
        icon: "undo",
        tone: :warn,
        testid: "commerce-provider-stat-back"
      }
    ]
  end

  defp through(%{by_hand: true}, _sums), do: gettext("no check needed")
  defp through(_provider, %{rate: nil}), do: gettext("no payment yet")

  defp through(_provider, %{rate: rate}),
    do: gettext("{$part} go through", part: Words.percent(rate))

  defp fees_note(%{by_hand: true}, _sums, _all), do: gettext("no provider fee")

  defp fees_note(_provider, sums, _all), do: sums.fees |> Report.share(sums.paid) |> of_moved()

  defp of_moved(nil), do: gettext("nothing moved yet")
  defp of_moved(part), do: gettext("{$part} of what it moved", part: Words.percent(part))

  defp back_note(nil), do: gettext("nothing came through it yet")

  defp back_note(part),
    do: gettext("{$part} of what came through it", part: Words.percent(part))

  defp mode_options do
    [%{value: "live", label: gettext("Live")}, %{value: "test", label: gettext("Test mode")}]
  end

  defp other(:test), do: :live
  defp other(:live), do: :test

  defp set_name(:test), do: gettext("Test keys")
  defp set_name(:live), do: gettext("Live keys")

  defp kept(true), do: {:ok, gettext("Saved")}
  defp kept(:unreadable), do: {:bad, gettext("Cannot be read")}
  defp kept(false), do: {:mute, gettext("Not saved")}

  defp kept_pill(kept) do
    {tone, label} = kept(kept)
    Design.pill(tone, label)
  end
end
