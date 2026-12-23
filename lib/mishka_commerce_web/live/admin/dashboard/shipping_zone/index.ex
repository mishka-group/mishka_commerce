# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.ShippingZone.Index do
  @moduledoc """
  One zone, `/admin/dashboard/commerce/shipping/zones/:id`: its rates, every country with the zone it is in, and what is
  offered near the shop without a courier when the store is at home in it.

  Everything is read and written in the zone's own store, for a master on All stores too. A zone of another store, one that is
  deleted and one that never was are the same "not here".

  The card of a country sends whether it should be in the zone or out of it, so two people who press at once do not undo each
  other. A press on a page whose zone went away meanwhile only reads the page again. After a zone is deleted, Shipping offers
  its Undo, but not to a master on All stores, whom it asks for a store first.

  ## Places

    * `commerce:zone:side` - a card of the narrow column, given the zone as its record

  The parcels of the zone, how long they took and what the postage cost join it with the orders.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.zone")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, RecordPage, Windows}
  alias MishkaCommerce.{Delivery, Events}
  alias MishkaCommerce.Delivery.{CountryRow, Kinds, ShippingRate, ShippingZone}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.{Components, Design, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Delivery.{Moves, Weightless, Words}
  alias MishkaCommerceWeb.Shared.{FormWindow, LiveSwitch, StoreName}
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @shipping "/admin/dashboard/commerce/shipping"
  @tables %{rates: "commerce-zone-rates", countries: "commerce-zone-countries"}
  @windows %{
    rate: "commerce-shipping-rate-new",
    rate_edit: "commerce-shipping-rate-edit",
    rename: "commerce-zone-rename"
  }
  @load [:countries, :offered_count, :rates]
  @moves ["rate_offer", "rate_withhold", "rate_first", "rate_remove", "zone_pause", "zone_resume"]
  @asked %{"ask_pause" => "zone_pause", "ask_remove" => "zone_gone"}
  @rate_facts [
    :name,
    :takes,
    :kind,
    :price_minor,
    :per_kg_minor,
    :free_from_minor,
    :steps,
    :data
  ]

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Shipping zone"),
        id: id,
        zone: nil,
        tables: @tables,
        windows: @windows
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> LiveSwitch.tables(["shipping", "store", "plugins"], &refresh/1)
      |> read()

    {:ok, new_socket}
  end

  defp read(%{assigns: %{id: id, current_user: user}} = socket) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         {:ok, %{removed_at: nil} = zone} <- zone(id, user),
         {:ok, %{currency: _currency} = profile} <-
           MishkaCommerce.public_store_profile(tenant: zone.site_id, not_found_error?: false) do
      about(socket, zone, profile, Reader.acting(user, zone.site_id))
    else
      _not_here -> assign(socket, :zone, nil)
    end
  end

  defp zone(id, %{site_id: nil} = master),
    do: MishkaCommerce.master_get_shipping_zone(id, actor: master, load: @load)

  defp zone(id, %{site_id: site_id} = user),
    do: MishkaCommerce.get_shipping_zone(id, actor: user, tenant: site_id, load: @load)

  defp about(socket, %{site_id: site_id} = zone, profile, scope) do
    assign(socket,
      page_title: zone.name,
      zone: zone,
      scope: scope,
      user: scope[:actor],
      store: StoreName.of(site_id),
      currency: profile.currency,
      unit: profile.weight_unit,
      home?: match?(%{id: id} when id == zone.id, Delivery.home_zone(site_id)),
      pickup:
        if(Delivery.on?(:pickup, site_id),
          do: MishkaCommerce.list_pickup_points!(scope),
          else: []
        ),
      local: MishkaCommerce.local_delivery!(scope),
      weightless: if(zone.paused, do: nil, else: Weightless.find(zone.rates, site_id))
    )
  end

  ## The buttons

  @impl true
  def handle_event(ask, _params, %{assigns: %{zone: %{} = zone}} = socket)
      when is_map_key(@asked, ask) do
    words =
      if ask == "ask_pause",
        do: Moves.ask_pause(zone, near?(socket.assigns)),
        else: Moves.ask_remove(zone)

    {:noreply, Ask.ask(socket, words, nil, @asked[ask])}
  end

  def handle_event("zone_gone", _params, %{assigns: %{zone: %{id: id}, scope: scope}} = socket) do
    case Moves.run("zone_remove", id, scope) do
      {:ok, _words, _undo} ->
        {:noreply, push_navigate(socket, to: path(socket, back(socket, id)))}

      {:error, words} ->
        {:noreply, said(socket, :error, words)}
    end
  end

  def handle_event("zone_" <> _way = move, _params, %{assigns: %{zone: %{id: id}}} = socket)
      when move in @moves,
      do: {:noreply, moved(socket, move, id)}

  def handle_event("rate_remove", %{"id" => id}, %{assigns: %{zone: %{}}} = socket),
    do: {:noreply, moved(socket, "rate_remove", id)}

  def handle_event(
        "zone_country",
        %{"id" => code, "in" => in?},
        %{assigns: %{zone: %{} = zone, scope: scope}} = socket
      )
      when is_binary(code) and is_boolean(in?) do
    moved = Moves.country(zone, code, in?, scope)
    {:noreply, done(moved, socket)}
  end

  def handle_event("commerce_part", %{"key" => key} = params, %{assigns: %{zone: %{}}} = socket),
    do: {:noreply, Slots.handle(Events.zone_side(), key, socket, params)}

  def handle_event(_event, _params, socket), do: {:noreply, refresh(socket)}

  defp back(%{assigns: %{current_user: %{site_id: nil}}}, _id), do: @shipping
  defp back(_socket, id), do: "#{@shipping}?deleted=#{id}"

  defp moved(%{assigns: %{scope: scope}} = socket, move, id),
    do: move |> Moves.run(id, scope) |> done(socket)

  defp done({:ok, words, undo}, socket), do: said(socket, :ok, words, undo: undo)
  defp done({:error, words}, socket), do: said(socket, :error, words)

  defp said(socket, tone, words, opts \\ []),
    do: socket |> refresh() |> Toast.push(tone, words, opts)

  ## What the lists and the forms tell the page

  @impl true
  def handle_info(
        {:row_action, "rate_ask_remove", %{"id" => id}},
        %{assigns: %{zone: %{} = zone, scope: scope}} = socket
      ) do
    new_socket =
      case Moves.find(ShippingRate, id, scope) do
        nil -> refresh(socket)
        rate -> Ask.ask(socket, Moves.ask_rate(rate, zone), nil, "rate_remove", %{"id" => id})
      end

    {:noreply, new_socket}
  end

  def handle_info({:row_action, move, %{"id" => id}}, %{assigns: %{zone: %{}}} = socket)
      when move in @moves,
      do: {:noreply, moved(socket, move, id)}

  def handle_info({:form_saved, :create, %ShippingRate{} = rate}, socket),
    do: {:noreply, said(socket, :ok, Moves.made(rate, socket.assigns.zone))}

  def handle_info({:form_saved, :update, %ShippingRate{id: id, name: name} = rate}, socket) do
    before = Enum.find(socket.assigns.zone.rates, &(&1.id == id))
    words = gettext("{$rate} is saved. New carts get the new price.", rate: name)
    {:noreply, said(socket, :ok, words, undo: before && Moves.before(before, @rate_facts, rate))}
  end

  def handle_info({:form_saved, :update, %ShippingZone{name: name} = zone}, socket) do
    undo = Moves.before(socket.assigns.zone, [:name], zone)
    words = gettext("The zone is called {$zone} now.", zone: name)
    {:noreply, said(socket, :ok, words, undo: undo)}
  end

  def handle_info({:toast_undo, undo}, %{assigns: %{scope: scope}} = socket) do
    new_socket =
      case Moves.take_back(undo, scope) do
        :ok -> said(socket, :info, gettext("It is as it was before."))
        {:ok, words} -> said(socket, :info, words)
        {:error, words} -> said(socket, :error, words)
      end

    {:noreply, new_socket}
  end

  def handle_info({:commerce, _area, _moment, _about} = message, socket),
    do: {:noreply, LivePage.heard_row(socket, message, %{}, &refresh/1)}

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp refresh(socket) do
    new_socket = read(socket)

    if new_socket.assigns.zone,
      do:
        Enum.each(@tables, fn {_name, id} -> send_update(Table, id: id, gervaz_refresh: true) end)

    new_socket
  end

  ## The words of the page

  defp under(%{zone: zone, store: store}) do
    [
      gettext("A zone of {$store}", store: store),
      Words.countries(length(zone.countries)),
      if(zone.paused,
        do: gettext("paused, no rate offered"),
        else: gettext("{$rates} offered", rates: Words.rates(zone.offered_count))
      )
    ]
    |> Enum.join(" · ")
  end

  defp stats(%{zone: %{rates: rates} = zone} = assigns) do
    offered = Enum.filter(rates, & &1.offered)
    free = Delivery.free_from(zone)
    {cheapest, for_whom} = cheapest(Kinds.cheapest(offered), assigns.currency)

    [
      %{
        label: gettext("Countries"),
        value: Localized.number(length(zone.countries)),
        note: Words.named(zone.countries),
        icon: "globe",
        tone: :blue,
        testid: "commerce-zone-stat-countries"
      },
      %{
        label: gettext("Rates offered"),
        value: Localized.number(length(offered)),
        note: gettext("of {$rates}", rates: Words.rates(length(rates))),
        icon: "truck",
        tone: :info,
        testid: "commerce-zone-stat-rates"
      },
      %{
        label: gettext("The cheapest"),
        value: cheapest,
        note: for_whom,
        icon: "coin",
        tone: :mute,
        testid: "commerce-zone-stat-cheapest"
      },
      %{
        label: gettext("Free from"),
        value: if(free, do: Kinds.amount(free, assigns.currency), else: gettext("Never")),
        note: gettext("what the items come to"),
        icon: "gift",
        tone: :ok,
        testid: "commerce-zone-stat-free"
      }
    ]
  end

  defp cheapest(nil, _currency),
    do: {gettext("Not known"), gettext("no price of our own is offered")}

  defp cheapest(%{minor: minor, from_minor: 0}, currency),
    do: {Kinds.amount(minor, currency), gettext("for a light parcel, before free delivery")}

  defp cheapest(%{minor: minor, from_minor: from, small_minor: small}, currency) do
    note =
      gettext("from a cart of {$from}, a small one pays from {$small}",
        from: Kinds.amount(from, currency),
        small: Kinds.amount(small, currency)
      )

    {Kinds.amount(minor, currency), note}
  end

  defp countries_said(%{countries: countries}) do
    gettext(
      "{$countries} in this zone. A country is in one zone at a time: picking one that is in another zone moves it here.",
      countries: Words.countries(length(countries))
    )
  end

  defp near(%{pickup: pickup, local: local, unit: unit}) do
    [
      %{
        icon: "store",
        title: gettext("Pickup at the shop"),
        note:
          if(pickup == [],
            do: gettext("Buyers cannot pick it at the checkout"),
            else:
              gettext("{$places}, always free",
                places: pickup |> Enum.map(& &1.name) |> Localized.list()
              )
          ),
        on?: pickup != []
      },
      %{
        icon: "pin",
        title: gettext("Local delivery"),
        note:
          if(local?(local),
            do: Words.local(local, unit),
            else: gettext("The store does not bring orders itself")
          ),
        on?: local?(local)
      }
    ]
  end

  defp near?(%{home?: home?, pickup: pickup, local: local}),
    do: home? and (pickup != [] or local?(local))

  defp local?(%{offered: true}), do: true
  defp local?(_off_or_not_set), do: false

  defp on_pill(true), do: Design.pill(:ok, gettext("On"))
  defp on_pill(false), do: Design.pill(:mute, gettext("Off"))

  defp defaults(%{zone: %{id: id, site_id: site_id}, currency: currency, unit: unit}),
    do: %{site_id: site_id, currency: currency, weight_unit: unit, zone_id: id}
end
