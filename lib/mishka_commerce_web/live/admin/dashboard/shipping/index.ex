# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Shipping.Index do
  @moduledoc """
  The delivery of one store, `/admin/dashboard/commerce/shipping`: its zones with their rates, pickup at the shop, its own
  delivery, a cart to try, its couriers, its boxes and what buyers are told.

  A master on All stores picks the store first. "Try a cart" asks the call the checkout asks (`MishkaCommerce.Delivery.offers/2`),
  away from the page, since a courier may take a moment.

  A zone that was deleted on its own page comes here with `?deleted=<id>`, and its Undo is offered once.

  ## Places

    * `commerce:shipping:pickup` - under the pickup places, such as lockers of a partner
    * `commerce:shipping:local` - under the store's own delivery, such as delivery slots

  A rate worked out by its own code is a plugin of `commerce:shipping:rates`, a courier one of `commerce:shipping:carriers`.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.shipping")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, Windows}
  alias MishkaCommerce.{Delivery, Events, Plugins}

  alias MishkaCommerce.Delivery.{
    Area,
    Box,
    CourierRow,
    Kinds,
    LocalDelivery,
    PickupPoint,
    Rates,
    ShippingRate,
    ShippingZone,
    TryPlace
  }

  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Plugin.Carrier
  alias MishkaCommerceWeb.{Components, Design, Slots, UIAdapter}
  alias MishkaCommerceWeb.FieldTypes.Countries
  alias MishkaCommerceWeb.Parts.Delivery.{Moves, TryOut, Weightless, Words}

  alias MishkaCommerceWeb.Shared.{
    FormWindow,
    LiveSwitch,
    Refusal,
    StoreName,
    StorePick,
    StoreSwitch
  }

  alias MishkaGervaz.Messages
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @path "/admin/dashboard/commerce/shipping"
  @tables %{
    zones: "commerce-shipping-zones",
    places: "commerce-shipping-places",
    couriers: "commerce-shipping-couriers",
    boxes: "commerce-shipping-boxes"
  }
  @windows %{
    zone: "commerce-shipping-zone-new",
    rate: "commerce-shipping-rate-new",
    rate_edit: "commerce-shipping-rate-edit",
    place: "commerce-shipping-place-new",
    place_edit: "commerce-shipping-place-edit",
    local: "commerce-shipping-local",
    box: "commerce-shipping-box-new",
    box_edit: "commerce-shipping-box-edit",
    gap: "commerce-shipping-gap"
  }
  @switches [:pickup, :live_prices, :show_takes, :same_day, :free_line]
  @keys Enum.map(@switches, &Delivery.key/1)
  @moves Moves.moves()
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
  @chips 8
  @sizes ~w(small usual big)
  @local_facts [:by, :postcodes, :distance, :price_minor, :from_minor, :arrives]
  @undo_seconds 60

  @impl true
  def mount(params, _session, %{assigns: %{current_user: user}} = socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Shipping"),
        site_id: user.site_id,
        site_name: StoreName.of(user.site_id),
        tables: @tables,
        windows: @windows,
        rules: StoreSwitch.rules(Area),
        try: %{country: nil, postcode: nil, size: "usual"},
        try_round: 0,
        answer: nil,
        cart: nil,
        zone_id: nil
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> LiveSwitch.tables(["shipping", "store", "plugins"], &refresh/1)
      |> read()
      |> deleted(params)

    {:ok, new_socket}
  end

  defp read(%{assigns: %{site_id: nil}} = socket), do: assign(socket, :store?, false)

  defp read(%{assigns: %{site_id: site_id}} = socket) do
    case MishkaCommerce.public_store_profile(tenant: site_id, not_found_error?: false) do
      {:ok, %{currency: _currency} = profile} ->
        read(socket, profile, Reader.opts(socket.assigns.current_user))

      _no_store ->
        assign(socket, :store?, false)
    end
  end

  defp read(%{assigns: %{site_id: site_id}} = socket, profile, scope) do
    %{currency: currency, weight_unit: unit} = profile
    home = Delivery.home(site_id)
    load = [:countries, :offered_count, :rates]
    zones = MishkaCommerce.list_shipping_zones!([load: load] ++ scope)
    uncovered = Delivery.uncovered(site_id)

    socket
    |> assign(
      store?: true,
      currency: currency,
      unit: unit,
      home: home,
      zones: zones,
      uncovered: uncovered,
      free_from: site_id |> Delivery.home_zone() |> Delivery.free_from(),
      on: Map.new(@switches, &{&1, Delivery.on?(&1, site_id)}),
      place_count: PickupPoint |> Ash.Query.for_read(:list, %{}, scope) |> Ash.count!(),
      local: MishkaCommerce.local_delivery!(scope),
      courier_count: length(Plugins.all(Carrier, site_id)),
      measured?: Rates.measures?(site_id),
      weightless:
        zones |> Enum.reject(& &1.paused) |> Enum.flat_map(& &1.rates) |> Weightless.find(site_id),
      countries: TryOut.countries(zones, home, uncovered)
    )
    |> ask()
  end

  defp ask(%{assigns: %{site_id: site_id, currency: currency, countries: countries}} = socket) do
    %{try: %{country: picked, size: size} = try} = socket.assigns
    first = with %{value: code} <- List.first(countries), do: code
    try = %{try | country: picked || first}
    place = Map.take(try, [:country, :postcode])
    new_socket = assign(socket, :try, try)

    if connected?(socket),
      do:
        Messages.start_async(new_socket, :try, fn ->
          TryOut.ask(site_id, currency, size, place)
        end),
      else: new_socket
  end

  defp deleted(%{assigns: %{store?: true, current_user: user}} = socket, %{"deleted" => id}) do
    with true <- connected?(socket),
         {:ok, id} <- Ecto.UUID.cast(id),
         {:ok, %{removed_at: %DateTime{} = at} = zone} <-
           MishkaCommerce.get_shipping_zone(id, Reader.opts(user)),
         true <- DateTime.diff(DateTime.utc_now(), at) < @undo_seconds do
      words = gettext("{$zone} is deleted, with its rates.", zone: zone.name)
      Toast.push(socket, :ok, words, undo: {:restore, id, ShippingZone})
    else
      _nothing_to_undo -> socket
    end
  end

  defp deleted(socket, _params), do: socket

  @impl true
  def handle_event("setting", %{"key" => key}, socket) when key in @keys,
    do: {:noreply, StoreSwitch.flip(socket, key, Area, &refresh/1)}

  def handle_event("try_country", %{"option" => country}, socket) do
    fresh = update(socket, :try_round, &(&1 + 1))
    {:noreply, try_with(fresh, %{country: country, postcode: nil})}
  end

  def handle_event("try_size", %{"option" => size}, socket) when size in @sizes,
    do: {:noreply, try_with(socket, %{size: size})}

  def handle_event("zone_add_rate", %{"id" => id}, socket) do
    socket = assign(socket, :zone_id, id)
    {:noreply, FormWindow.show(socket, @windows.rate)}
  end

  def handle_event("gap", _params, socket),
    do: {:noreply, Windows.open(socket, @windows.gap, :drawer)}

  def handle_event("gap_zone", _params, socket) do
    socket = Windows.close(socket, @windows.gap)
    {:noreply, FormWindow.show(socket, @windows.zone)}
  end

  def handle_event("local", _params, %{assigns: %{local: local}} = socket),
    do: {:noreply, local(local, socket)}

  def handle_event(move, %{"id" => id}, socket) when move in @moves,
    do: {:noreply, moved(socket, move, id)}

  def handle_event("commerce_part", %{"key" => key} = params, socket) do
    places = [Events.shipping_pickup(), Events.shipping_local()]
    {:noreply, Enum.reduce(places, socket, &Slots.handle(&1, key, &2, params))}
  end

  defp try_with(%{assigns: %{try: try}} = socket, change),
    do: socket |> assign(try: Map.merge(try, change), answer: nil, cart: nil) |> ask()

  defp local(nil, socket), do: FormWindow.show(socket, @windows.local)

  defp local(%{offered: true} = local, socket) do
    local
    |> MishkaCommerce.withhold_local_delivery(scope(socket))
    |> local_said(gettext("Local delivery is no longer offered."), socket)
  end

  defp local(local, socket) do
    local
    |> MishkaCommerce.offer_local_delivery(scope(socket))
    |> local_said(gettext("Local delivery is offered at the checkout now."), socket)
  end

  defp local_said({:ok, _local}, words, socket), do: said(socket, :ok, words)

  defp local_said({:error, error}, _words, socket),
    do: said(socket, :error, Refusal.sentence(error))

  defp moved(socket, move, id) do
    case Moves.run(move, id, scope(socket)) do
      {:ok, words, undo} -> said(socket, :ok, words, undo: undo)
      {:error, words} -> said(socket, :error, words)
    end
  end

  defp said(socket, tone, words, opts \\ []),
    do: socket |> refresh() |> Toast.push(tone, words, opts)

  defp scope(%{assigns: %{current_user: user}}), do: Reader.opts(user)

  @impl true
  def handle_async(:try, {:ok, {:ok, {answer, cart}}}, socket),
    do: {:noreply, assign(socket, answer: answer, cart: cart)}

  def handle_async(:try, _failed, socket), do: {:noreply, assign(socket, :answer, :error)}

  ## What the lists and the forms tell the page

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, @path)}

  def handle_info({:try_place, place}, %{assigns: %{try: try}} = socket) do
    if Map.merge(try, place) == try,
      do: {:noreply, socket},
      else: {:noreply, try_with(socket, place)}
  end

  def handle_info({:row_action, "place_ask_remove", %{"id" => id}}, socket) do
    new_socket =
      case Moves.find(PickupPoint, id, scope(socket)) do
        nil -> refresh(socket)
        place -> Ask.ask(socket, Moves.ask_place(place), nil, "place_remove", %{"id" => id})
      end

    {:noreply, new_socket}
  end

  def handle_info({:row_action, move, %{"id" => id}}, socket) when move in @moves,
    do: {:noreply, moved(socket, move, id)}

  def handle_info({:form_saved, mode, record}, socket),
    do: {:noreply, saved(mode, record, assign(socket, :zone_id, nil))}

  def handle_info({:toast_undo, undo}, socket) do
    new_socket =
      case Moves.take_back(undo, scope(socket)) do
        :ok -> said(socket, :info, gettext("It is as it was before."))
        {:ok, words} -> said(socket, :info, words)
        {:error, words} -> said(socket, :error, words)
      end

    {:noreply, new_socket}
  end

  def handle_info({:commerce, _area, _moment, _about} = message, socket),
    do: {:noreply, LivePage.heard_row(socket, message, %{}, &refresh/1)}

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp saved(:create, %ShippingZone{id: id, name: name} = zone, socket) do
    words = gettext("{$zone} is made. Add a rate so buyers there can check out.", zone: name)
    link = [navigate: path(socket, Words.path(zone)), link_label: gettext("Open it")]
    said(assign(socket, :zone_id, id), :ok, words, link)
  end

  defp saved(:create, %ShippingRate{zone_id: zone_id} = rate, socket) do
    zone = Enum.find(socket.assigns.zones, &(&1.id == zone_id)) || %{}
    said(socket, :ok, Moves.made(rate, zone))
  end

  defp saved(_mode, %TryPlace{}, socket), do: socket

  defp saved(:update, %ShippingRate{id: id, name: name} = rate, socket) do
    before = socket.assigns.zones |> Enum.flat_map(& &1.rates) |> Enum.find(&(&1.id == id))
    undo = before && Moves.before(before, @rate_facts, rate)
    words = gettext("{$rate} is saved. New carts get the new price.", rate: name)
    said(socket, :ok, words, undo: undo)
  end

  defp saved(:create, %PickupPoint{id: id, name: name}, socket) do
    words = [place: name, store: socket.assigns.site_name]

    said(socket, :ok, gettext("{$place} is a pickup place of {$store} now.", words),
      undo: {:move, id, "place_remove"}
    )
  end

  defp saved(mode, %LocalDelivery{} = local, %{assigns: %{local: before}} = socket) do
    words = Words.local(local, socket.assigns.unit)
    undo = local_undo(mode, before, local)
    said(socket, :ok, gettext("Local delivery: {$rule}.", rule: words), undo: undo)
  end

  defp saved(:create, %Box{name: name}, socket),
    do: said(socket, :ok, gettext("{$box} is added to the boxes.", box: name))

  defp saved(_update, %{name: name}, socket),
    do: said(socket, :ok, gettext("{$name} is saved.", name: name))

  defp local_undo(:update, %LocalDelivery{} = before, saved),
    do: Moves.before(before, @local_facts, saved)

  defp local_undo(_create, _none, %{id: id}), do: {:move, id, "local_withhold"}

  defp refresh(socket) do
    new_socket = read(socket)

    if new_socket.assigns.store?,
      do:
        Enum.each(@tables, fn {_name, id} -> send_update(Table, id: id, gervaz_refresh: true) end)

    new_socket
  end

  ## The words of the page

  defp said_of(%{store?: false}),
    do: gettext("Where each store delivers, and what a delivery costs.")

  defp said_of(%{zones: zones} = assigns) do
    case Enum.reject(zones, & &1.paused) do
      [] ->
        gettext("No zone delivers now, so no buyer can finish the checkout.")

      live ->
        [
          gettext("{$rates} offered to buyers in {$countries}.",
            rates: live |> Enum.sum_by(& &1.offered_count) |> Words.rates(),
            countries: Words.countries(covered(assigns))
          ),
          assigns.free_from &&
            gettext("Free delivery at home from {$amount}.",
              amount: Kinds.amount(assigns.free_from, assigns.currency)
            ),
          gettext("A new price counts for new carts; orders already placed keep theirs.")
        ]
        |> Enum.filter(& &1)
        |> Enum.join(" ")
    end
  end

  defp covered(%{zones: zones}) do
    codes = zones |> Enum.reject(& &1.paused) |> Enum.flat_map(& &1.countries)

    if "*" in codes do
      paused = zones |> Enum.filter(& &1.paused) |> Enum.flat_map(& &1.countries)
      length(Countries.codes() -- paused)
    else
      length(codes)
    end
  end

  defp cover_said(assigns) do
    gettext("{$countries} of {$all} in the list",
      countries: Words.countries(covered(assigns)),
      all: length(Countries.codes())
    )
  end

  defp stats(%{zones: zones} = assigns) do
    paused = Enum.count(zones, & &1.paused)

    [
      %{
        label: gettext("Zones"),
        value: Localized.number(length(zones)),
        note: paused_said(paused),
        icon: "globe",
        tone: :blue,
        testid: "commerce-shipping-stat-zones"
      },
      %{
        label: gettext("Countries you deliver to"),
        value: Localized.number(covered(assigns)),
        note: gap_note(assigns.uncovered),
        icon: "pin",
        tone: :ok,
        testid: "commerce-shipping-stat-countries"
      },
      %{
        label: gettext("Free delivery at home"),
        value: free_said(assigns),
        note:
          if(assigns.free_from,
            do: gettext("for a cart from this amount"),
            else: gettext("no rate at home goes free")
          ),
        icon: "gift",
        tone: :warn,
        testid: "commerce-shipping-stat-free"
      },
      %{
        label: gettext("Without a courier"),
        value: Localized.number(Enum.count([pickup?(assigns), local?(assigns)], & &1)),
        note: near_said(pickup?(assigns), local?(assigns)),
        icon: "store",
        tone: :mute,
        testid: "commerce-shipping-stat-near"
      }
    ]
  end

  defp paused_said(0), do: gettext("all of them deliver")

  defp paused_said(count),
    do: gettext("{$count} paused", count: count)

  defp gap_note([]), do: gettext("every country is in a zone")

  defp gap_note(codes),
    do: gettext("{$countries} in no zone", countries: Words.countries(length(codes)))

  defp free_said(%{free_from: nil}), do: gettext("Never")
  defp free_said(%{free_from: minor, currency: currency}), do: Kinds.amount(minor, currency)

  defp near_said(true, true), do: gettext("pickup and local delivery")
  defp near_said(true, false), do: gettext("pickup at the shop")
  defp near_said(false, true), do: gettext("local delivery")
  defp near_said(false, false), do: gettext("no pickup, no local delivery")

  defp pickup?(%{on: %{pickup: on?}, place_count: count}), do: on? and count > 0

  defp local?(%{local: %{offered: true}}), do: true
  defp local?(_assigns), do: false

  defp pickup_pill(%{place_count: count} = assigns) do
    cond do
      pickup?(assigns) -> Design.pill(:ok, places(count))
      assigns.on.pickup -> Design.pill(:warn, gettext("Needs a place"))
      true -> Design.pill(:mute, gettext("Off"))
    end
  end

  defp places(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} place}}\n* {{{$count} places}}",
      count: count
    )
  end

  defp local_pill(%{local: nil}), do: Design.pill(:mute, gettext("Not set up"))
  defp local_pill(%{local: %{offered: true}}), do: Design.pill(:ok, gettext("On"))
  defp local_pill(_off), do: Design.pill(:mute, gettext("Off"))

  defp codes(%{by: :postcode, postcodes: codes}), do: Enum.split(codes, @chips)
  defp codes(_by_distance), do: {[], []}

  defp gap_said([one]),
    do:
      gettext("{$country} is in no zone, so nobody there can order.",
        country: Countries.name(one)
      )

  defp gap_said(codes) do
    gettext(
      "{$countries} are in no zone. A buyer there reads that you do not deliver to them yet.",
      countries: Words.countries(length(codes))
    )
  end

  defp defaults(%{site_id: site_id, currency: currency, unit: unit, home: home}, more \\ %{}),
    do: Map.merge(%{site_id: site_id, currency: currency, weight_unit: unit, home: home}, more)

  defp rate_defaults(%{zones: zones, zone_id: picked} = assigns) do
    zone = Enum.find(zones, &(&1.id == picked)) || List.first(zones)
    defaults(assigns, if(zone, do: %{zone_id: zone.id}, else: %{}))
  end

  defp key(switch), do: Delivery.key(switch)
end
