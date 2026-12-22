# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Payments.Index do
  @moduledoc """
  How one store is paid, `/admin/dashboard/commerce/payments`.

    * **Providers**: every one that is installed, with where the store stands (`MishkaCommerce.Pay.ProviderRow`). One is
      connected here and opens its own page.
    * **Needs you**: money that came and has no order (`MishkaCommerce.Pay.Fragments.PaymentNeeds`). It is accepted or
      given back, by the rules of `MishkaCommerce.Pay`.
    * **Ways to pay** in the order a buyer sees them (`MishkaCommerce.Pay.WayRow`), with the payment step as the buyer sees
      it.
    * **What failed and why**, and the rules of the money, which are settings of the store.

  The figures are of the last 30 days and of real money alone (`MishkaCommerce.Pay.Report`). Nothing here calls a provider
  but a press on "Give back". A link to a page of another lane is drawn once that page is there
  (`MishkaCommerceWeb.Shared.Pages`).

  A provider is a plugin of Mishka Pay and stands in the list by being installed; a way to pay is a plugin of
  `commerce:provider:methods`.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.payments")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.{Money, Pay, Settings, Topics}
  alias MishkaCommerce.Pay.{Connection, Payment, ProviderRow, Report, Tax, WayRow}
  alias MishkaCommerceWeb.{Components, Design, UIAdapter}
  alias MishkaCommerceWeb.Parts.Pay.{Asked, Words}
  alias MishkaCommerceWeb.Shared.{FormWindow, Pages, Refusal, StoreHost, StoreName, StorePick}
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @path "/admin/dashboard/commerce/payments"
  @connect "commerce-payments-connect"
  @tables %{
    providers: "commerce-payments-providers",
    ways: "commerce-payments-ways",
    needs: "commerce-payments-needs"
  }
  @after_failure [
    "commerce.pay.link_after_failure",
    "commerce.pay.offer_others_after_failure"
  ]
  @rules [
    "commerce.pay.capture_when_sent",
    "commerce.pay.keep_card",
    "commerce.pay.keep_stock_unpaid",
    "commerce.pay.test_banner"
  ]

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket), do: Topics.subscribe(["payments", "plugins", "store"], user.site_id)

    new_socket =
      socket
      |> assign(
        page_title: gettext("Payments"),
        site_id: user.site_id,
        site_name: StoreName.of(user.site_id),
        host: StoreHost.of(user.site_id),
        picked: nil,
        connect: @connect,
        tables: @tables
      )
      |> read()
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()

    {:ok, new_socket}
  end

  defp read(%{assigns: %{site_id: nil}} = socket), do: assign(socket, :store?, false)

  defp read(%{assigns: %{site_id: site_id}} = socket) do
    case MishkaCommerce.public_store_profile(tenant: site_id, not_found_error?: false) do
      {:ok, %{currency: currency}} -> read(socket, site_id, currency)
      _no_store -> assign(socket, :store?, false)
    end
  end

  defp read(socket, site_id, currency) do
    scope = scope(socket)
    providers = MishkaCommerce.pay_provider_rows!(scope)
    report = MishkaCommerce.payment_report!(scope)
    by_hand = for %{by_hand: true, id: id} <- providers, do: id

    assign(socket,
      store?: true,
      currency: currency,
      providers: providers,
      ways: MishkaCommerce.pay_way_rows!(scope),
      paid: Report.sums(report, &(&1.provider not in by_hand)),
      all: Report.sums(report),
      reasons: Report.reasons(report),
      blocked: Report.blocked(report),
      disputes: scope |> MishkaCommerce.open_disputes!() |> length(),
      waiting: waiting(scope),
      rules: Asked.rules(),
      settings: Map.new(@after_failure ++ @rules, &{&1, Settings.get(&1, site_id)}),
      prices_with_tax?: Settings.get("commerce.tax.in_prices", site_id),
      tax_places: tax_places(site_id, scope),
      step: step(site_id, paid_usual(report))
    )
  end

  # The payment step in the language the shop is written in, whatever the reader's own is.
  defp step(site_id, usual) do
    language = site_id |> Languages.site() |> hd()

    in_shop(language, fn ->
      %{
        language: language,
        direction: Languages.direction(language),
        title: gettext("Payment"),
        ways: Pay.ways(site_id),
        press: if(usual, do: gettext("Pay {$amount}", amount: usual), else: gettext("Pay")),
        usual: usual
      }
    end)
  end

  defp paid_usual(report), do: report |> Report.sums() |> usual_cart()

  defp waiting(scope) do
    %{count: count} =
      MishkaCommerce.payments_that_need_you!([page: [limit: 1, count: true]] ++ scope)

    count
  end

  defp tax_places(site_id, scope) do
    case Tax.account(site_id) do
      {:ok, %{key_set: key_set}} -> key_set |> MishkaCommerce.tax_places!(scope) |> length()
      {:off, _why} -> 0
    end
  end

  @impl true
  def handle_event("setting", %{"key" => key}, socket)
      when key in @after_failure or key in @rules do
    {:noreply, Asked.flip(socket, key, &refresh/1)}
  end

  def handle_event("payment_accept_now", %{"id" => id}, socket) do
    {:noreply,
     with_payment(
       socket,
       id,
       &Pay.accept/2,
       gettext("The payment is accepted. Its order is being made.")
     )}
  end

  def handle_event("payment_give_back_now", %{"id" => id}, socket),
    do:
      {:noreply,
       with_payment(
         socket,
         id,
         &Pay.give_back/2,
         gettext("The money is on its way back to the buyer.")
       )}

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, @path)}

  def handle_info({:row_action, "provider_connect", %{"id" => id}}, socket),
    do: {:noreply, connect(socket, Enum.find(socket.assigns.providers, &(&1.id == id)))}

  def handle_info({:row_action, "move", %{"id" => id, "to" => to}}, socket),
    do: {:noreply, move(socket, id, to)}

  def handle_info({:row_action, "way_switch", %{"id" => id, "on" => on?}}, socket),
    do: {:noreply, Asked.offer(socket, id, on? == true, &refresh/1)}

  def handle_info({:row_action, "payment_accept", %{"id" => id}}, socket),
    do: {:noreply, Asked.payment(socket, id, "payment_accept_now", :accept)}

  def handle_info({:row_action, "payment_give_back", %{"id" => id}}, socket),
    do: {:noreply, Asked.payment(socket, id, "payment_give_back_now", :give_back)}

  def handle_info({:row_action, "payment_put_away", %{"id" => id}}, socket) do
    {:noreply,
     with_payment(
       socket,
       id,
       &MishkaCommerce.put_payment_away/2,
       gettext("It is out of the list.")
     )}
  end

  def handle_info({:form_saved, :create, %Connection{} = connection}, socket) do
    new_socket =
      socket
      |> Toast.push(:ok, Asked.connected(connection, socket.assigns.site_name))
      |> push_navigate(to: path(socket, @path <> "/" <> connection.provider))

    {:noreply, new_socket}
  end

  def handle_info({:commerce, _area, _moment, _about}, socket), do: {:noreply, refresh(socket)}
  def handle_info(_not_ours, socket), do: {:noreply, socket}

  # One that was connected before still has its keys, so it is only turned on again.
  defp connect(socket, %{state: :broken, id: id}), do: Asked.reconnect(socket, id, &refresh/1)

  defp connect(socket, %{id: id}),
    do: socket |> assign(:picked, id) |> FormWindow.show(@connect)

  defp connect(socket, nil), do: refresh(socket)

  # The list keeps its own order, so it is told, and nothing jumps under the pointer.
  defp move(socket, id, to) do
    with {:ok, way} <- MishkaCommerce.pay_way(id, scope(socket)),
         {:ok, _moved} <- MishkaCommerce.move_pay_way(way, to, scope(socket)) do
      new_socket = read(socket)
      Table.reorder(@tables.ways, new_socket.assigns.ways)
      new_socket
    else
      {:error, error} -> socket |> refresh() |> Toast.push(:error, Refusal.sentence(error))
    end
  end

  # The payment is read again as the person who pressed, so an id of another store finds nothing.
  defp with_payment(socket, id, fun, said) do
    with {:ok, payment} <- MishkaCommerce.payment(id, scope(socket)),
         {:ok, _done} <- fun.(payment, scope(socket)) do
      socket |> refresh() |> Toast.push(:ok, said)
    else
      {:error, sentence} when is_binary(sentence) ->
        socket |> refresh() |> Toast.push(:error, sentence)

      {:error, error} ->
        socket |> refresh() |> Toast.push(:error, Refusal.sentence(error))
    end
  end

  defp scope(%{assigns: %{site_id: site_id, current_user: actor}}),
    do: [tenant: site_id, actor: actor]

  defp refresh(socket) do
    case read(socket) do
      %{assigns: %{store?: true}} = new_socket ->
        for {_name, id} <- @tables, do: send_update(Table, id: id, gervaz_refresh: true)
        new_socket

      new_socket ->
        new_socket
    end
  end

  defp free(providers), do: for(%{state: :not_connected, id: id} <- providers, do: id)

  defp offered(ways), do: Enum.filter(ways, &(&1.offered and &1.open))

  # How often the ways that are offered now go through, each weighed by how much it is used.
  defp goes_through(ways) do
    sums = for way <- offered(ways), do: way.sums
    Report.part(Enum.sum_by(sums, & &1.through), Enum.sum_by(sums, &(&1.through + &1.failed)))
  end

  defp stats(%{paid: paid, all: all, ways: ways} = assigns) do
    [
      %{
        label: gettext("Paid through providers"),
        value: Money.format(paid.paid),
        note: gone(assigns.providers) || gettext("the last 30 days"),
        icon: "card",
        testid: "commerce-payments-stat-paid"
      },
      %{
        label: gettext("Payments that go through"),
        value: ways |> goes_through() |> Words.percent(),
        note: through_note(offered(ways)),
        icon: "check",
        tone: :ok,
        testid: "commerce-payments-stat-through"
      },
      %{
        label: gettext("Provider fees"),
        value: Money.format(paid.fees),
        note: paid.fees |> Report.share(all.paid) |> of_sales(),
        icon: "percent",
        tone: :mute,
        testid: "commerce-payments-stat-fees"
      }
    ]
  end

  defp gone(providers) do
    case for(%{state: :broken, name: name} <- providers, do: name) do
      [] -> nil
      names -> gettext("{$providers}: no new payments", providers: Localized.list(names))
    end
  end

  defp of_sales(nil), do: gettext("no sale in 30 days")
  defp of_sales(part), do: gettext("{$part} of the sales of 30 days", part: Words.percent(part))

  defp through_note([]), do: gettext("no way to pay is offered")
  defp through_note(_ways), do: gettext("with the ways offered now")

  defp said_of(%{store?: true, ways: ways} = assigns) do
    case goes_through(ways) do
      nil ->
        counted(assigns)

      rate ->
        gettext("{$counted} {$part} of the payments go through.",
          counted: counted(assigns),
          part: Words.percent(rate)
        )
    end
  end

  defp said_of(_no_store),
    do: gettext("How each store is paid: its providers and its ways to pay.")

  defp counted(%{providers: providers, ways: ways}) do
    on = Enum.count(providers, &(&1.state in [:connected, :test]))

    gettext("{$providers} and {$ways}.",
      providers:
        gettext(
          ".input {$count :number}\n.match $count\none {{{$count} provider}}\n* {{{$count} providers}}",
          count: on
        ),
      ways:
        gettext(
          ".input {$count :number}\n.match $count\none {{{$count} way to pay}}\n* {{{$count} ways to pay}}",
          count: length(offered(ways))
        )
    )
  end

  # The way that goes through most often, and whether it stands where most buyers begin.
  defp best_said(ways) do
    offered = offered(ways)

    case offered |> Enum.filter(& &1.sums.rate) |> Enum.max_by(& &1.sums.rate, fn -> nil end) do
      nil when offered == [] ->
        gettext("No way to pay is offered, so nobody can buy.")

      nil ->
        gettext("The ways offered have no payment yet.")

      best ->
        said = [way: best.name, part: Words.percent(best.sums.rate)]

        if hd(offered).id == best.id,
          do:
            gettext(
              "{$way} goes through most often, {$part} of the time. It is on top already.",
              said
            ),
          else:
            gettext(
              "{$way} goes through most often, {$part} of the time. Moving it to the top can lift the paid orders.",
              said
            )
    end
  end

  defp failed_said(count) do
    gettext("{$payments} failed in 30 days. Nothing was charged.",
      payments: Words.payments(count)
    )
  end

  defp failures(reasons) do
    most = reasons |> Enum.map(&elem(&1, 1)) |> Enum.max()
    all = Enum.sum_by(reasons, &elem(&1, 1))

    for {reason, count} <- reasons do
      %{
        key: reason,
        label: Words.reason(reason),
        count: count,
        most: max(most, 1),
        tip:
          gettext("{$payments}, {$part} of the failed ones",
            payments: Words.payments(count),
            part: Words.percent(Report.part(count, all) || 0.0)
          )
      }
    end
  end

  # What a payment usually comes to here, once somebody paid.
  defp usual_cart(%{through: 0}), do: nil

  defp usual_cart(%{paid: %Money{minor: minor} = paid, through: count}),
    do: Money.format(%{paid | minor: div(minor, count)})

  defp in_shop(language, fun), do: Gettext.with_locale(MishkaCmsCore.Gettext, language, fun)

  defp open_dispute(0), do: Design.pill(:ok, gettext("Nothing open"))

  defp open_dispute(count) do
    said =
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} open dispute}}\n* {{{$count} open disputes}}",
        count: count
      )

    Design.pill(:bad, said)
  end

  defp tax_said(assigns) do
    inside =
      if assigns.prices_with_tax?,
        do: gettext("Tax is inside the prices"),
        else: gettext("Tax is added at the checkout")

    gettext("{$prices}. {$places}.",
      prices: inside,
      places:
        gettext(
          ".input {$count :number}\n.match $count\n0 {{Nothing is collected yet}}\none {{Collected in {$count} place}}\n* {{Collected in {$count} places}}",
          count: assigns.tax_places
        )
    )
  end

  defp step_said(%{usual: nil}, store), do: gettext("The checkout of {$store}.", store: store)

  defp step_said(%{usual: usual}, store),
    do: gettext("A usual cart of {$amount} in {$store}.", amount: usual, store: store)

  defp after_failure, do: @after_failure
  defp rules, do: @rules
  defp last(key), do: key |> String.split(".") |> List.last() |> String.replace("_", "-")
end
