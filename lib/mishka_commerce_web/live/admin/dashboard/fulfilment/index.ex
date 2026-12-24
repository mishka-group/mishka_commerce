# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Fulfilment.Index do
  @moduledoc """
  Everything that has to leave, `/admin/dashboard/commerce/fulfilment` (#44): a lane for each step, a row an order, and on each row the one next thing to do. It is made for a
  phone in a hand: one wide button a row, and one for everything that waits.

    * **The rows** are `MishkaCommerce.Delivery.ToSend`, which has no price and no email. The lane is in the address of the page, and without one it is the first that has work.
    * **The pick list** (`?view=list`) is `MishkaCommerce.Delivery.PickRow`: what to take off the shelf, each variant once.
    * **What a press does** is `MishkaCommerceWeb.Parts.Delivery.ParcelMoves`. A press the buyers are written to at once asks first and has no Undo.
    * **Beside it** stand the couriers and how fast the store sends (`MishkaCommerce.Delivery.Pace`), and what happens as a parcel is handed over.

  A master on All stores sees the store of each row, and each parcel is moved in its own store. The switches are of one store, so they are locked there.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.fulfilment")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.{Delivery, Mail}
  alias MishkaCommerce.Delivery.{Area, Couriers, FetchForm, Pace, PackForm, PickRow, ToSend}
  alias MishkaCommerceWeb.{Components, ParcelPaperController, UIAdapter}
  alias MishkaCommerceWeb.Parts.Delivery.{ParcelFields, ParcelMoves, ParcelWords}
  alias MishkaCommerceWeb.Parts.Orders.{FlowWords, OrderWords}
  alias MishkaCommerceWeb.Shared.{FormWindow, LiveSwitch, Refusal, StoreSwitch}
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Table.Web.UrlSync
  alias MishkaGervaz.Toast

  @ids %{
    table: "commerce-fulfilment-table",
    list: "commerce-pick-list-table",
    pack: "commerce-fulfilment-pack",
    fetch: "commerce-fulfilment-fetch"
  }
  @work ~w(pick pack waits)
  @switches [:slip_with_label, :signature]
  @keys Enum.map(@switches, &Delivery.key/1)

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Fulfilment"),
        ids: @ids,
        site_id: user.site_id,
        packing: %{},
        fetching: %{},
        about: nil,
        moves?: ParcelMoves.may?(user, :order_move),
        rules: StoreSwitch.rules(Area)
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> LiveSwitch.tables(["orders", "shipments"], &news/1)
      |> read()

    {:ok, new_socket}
  end

  defp news(socket) do
    send_update(Table, id: @ids.table, gervaz_refresh: true)
    if socket.assigns.view == "list", do: send_update(Table, id: @ids.list, gervaz_refresh: true)
    read(socket)
  end

  defp read(%{assigns: %{current_user: user, site_id: site_id}} = socket) do
    assign(socket,
      counts: ToSend.counts(user),
      pace: Pace.of(user),
      sells?: site_id != nil and Couriers.selling(site_id) != [],
      on: if(site_id, do: Map.new(@switches, &{&1, Delivery.on?(&1, site_id)}), else: %{}),
      mails?: site_id != nil and ParcelMoves.mails?("shipped", site_id)
    )
  end

  @impl true
  def handle_params(params, uri, socket) do
    new_socket =
      assign(socket,
        url_state: params |> UrlSync.decode(uri, ToSend) |> in_a_lane(socket.assigns.counts),
        view: if(params["view"] == "list", do: "list", else: "orders")
      )

    {:noreply, new_socket}
  end

  defp in_a_lane(%{filters: filters} = url_state, counts) do
    first = Enum.find(@work, "pack", &(counts[&1] > 0))
    %{url_state | filters: Map.put_new(filters, :lane, first)}
  end

  ## The buttons of the page

  @impl true
  def handle_event("view", %{"value" => view}, socket) when view in ["orders", "list"] do
    to = path(socket, "/admin/dashboard/commerce/fulfilment")
    {:noreply, push_patch(socket, to: if(view == "list", do: to <> "?view=list", else: to))}
  end

  def handle_event("ask_pack_all", _params, %{assigns: %{current_user: user} = assigns} = socket) do
    case packable(user) do
      [] ->
        {:noreply, Toast.push(socket, :info, gettext("Nothing waits to be packed."))}

      orders ->
        confirm = [
          title: gettext("Pack {$orders}?", orders: OrderWords.orders(length(orders))),
          body: pack_all_words(assigns.sells?),
          tone: :info,
          confirm_label: gettext("Pack them")
        ]

        ids = Enum.map(orders, & &1.id)
        {:noreply, Ask.ask(socket, confirm, nil, &packed_all(&1, ids))}
    end
  end

  def handle_event("ask_hand_over", _params, %{assigns: %{current_user: user}} = socket) do
    case ParcelMoves.waiting(user) do
      [] -> {:noreply, Toast.push(socket, :info, gettext("No parcel waits for a courier."))}
      parcels -> {:noreply, hand_over(socket, parcels)}
    end
  end

  def handle_event("setting", %{"key" => key}, %{assigns: %{site_id: "" <> _id}} = socket)
      when key in @keys,
      do: {:noreply, StoreSwitch.flip(socket, key, Area, &read/1)}

  def handle_event("mails", _params, %{assigns: %{site_id: "" <> site_id} = assigns} = socket) do
    on? = not assigns.mails?

    case Mail.Templates.switch("shipped", on?, tenant: site_id, actor: assigns.current_user) do
      {:ok, _saved} ->
        words =
          if on?,
            do: gettext("Each buyer gets the tracking number as their parcel leaves."),
            else: gettext("Nobody is written to as a parcel leaves.")

        new_socket = socket |> read() |> Toast.push(:ok, words)
        {:noreply, new_socket}

      {:error, error} ->
        {:noreply, Toast.push(socket, :error, Refusal.sentence(error))}
    end
  end

  def handle_event(_another, _params, socket), do: {:noreply, socket}

  defp packable(user) do
    for order <- ParcelMoves.in_lane("pick", user) ++ ParcelMoves.in_lane("pack", user),
        not order.picked_up and order.to_pack.left > 0,
        do: order
  end

  defp pack_all_words(true),
    do:
      gettext(
        "Each goes in your usual box with all that is in it, and its label is bought from the courier the buyer picked. This cannot be taken back. What the buyer fetches and what is on hold is left out."
      )

  defp pack_all_words(false),
    do:
      gettext(
        "Each goes in your usual box with all that is in it. What the buyer fetches and what is on hold is left out."
      )

  defp packed_all(%{assigns: %{current_user: user, sells?: sells?}} = socket, ids) do
    {done, why} = ids |> ParcelMoves.orders(user) |> ParcelMoves.pack_all(user)
    undo = if sells?, do: [], else: [undo: {:parcel_undo, :open, Enum.map(done, & &1.id)}]
    socket |> said(done, why, &packed_words/1, undo) |> news()
  end

  defp packed_words(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} order is packed. It waits for the courier.}}\n* {{{$count} orders are packed. They wait for the courier.}}",
      count: count
    )
  end

  defp hand_over(
         %{assigns: %{current_user: user}} = socket,
         [%{site_id: site_id} | _more] = parcels
       ) do
    ids = Enum.map(parcels, & &1.id)

    if ParcelMoves.mails?("shipped", site_id) do
      confirm = [
        title: gettext("Hand over {$parcels}?", parcels: ParcelWords.parcels(length(parcels))),
        body:
          gettext(
            "Only when the courier has them. Each buyer gets the tracking number by email, so this cannot be taken back here."
          ),
        tone: :info,
        confirm_label: gettext("The courier has them")
      ]

      Ask.ask(socket, confirm, nil, &handed(&1, ids, user, []))
    else
      handed(socket, ids, user, undo: {:parcel_undo, :take_back, ids})
    end
  end

  defp handed(socket, ids, user, undo) do
    {done, why} = ParcelMoves.each(:hand_over, ParcelMoves.parcels(ids, user), user)
    socket |> said(done, why, &handed_words/1, undo) |> news()
  end

  defp handed_words(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} parcel is with the courier.}}\n* {{{$count} parcels are with the courier.}}",
      count: count
    )
  end

  defp said(socket, [], why, _words, _undo),
    do:
      Toast.push(
        socket,
        :warn,
        why || gettext("Somebody was faster: there is nothing left to do.")
      )

  defp said(socket, done, nil, words, undo),
    do: Toast.push(socket, :ok, words.(length(done)), undo)

  defp said(socket, done, why, words, undo) do
    sentence =
      gettext("{$done} Not all of them: {$why}", done: words.(length(done)), why: why)

    Toast.push(socket, :warn, sentence, undo ++ [ms: 9_000])
  end

  ## The button of a row

  @impl true
  def handle_info({:row_action, "next_step", %{"id" => id, "step" => step} = press}, socket) do
    case ParcelMoves.orders([id], socket.assigns.current_user) do
      [order] -> {:noreply, next(step, order, press, socket)}
      [] -> {:noreply, news(socket)}
    end
  end

  def handle_info({:toast_undo, {:parcel_undo, action, ids}}, socket) do
    new_socket = socket |> ParcelMoves.undo(action, ids) |> news()
    {:noreply, new_socket}
  end

  def handle_info({:toast_undo, {:step_undo, id, step}}, socket) do
    %{current_user: user} = socket.assigns

    new_socket =
      case ParcelMoves.step_back(id, step, user) do
        :ok -> Toast.push(socket, :info, gettext("Taken back."))
        {:error, sentence} -> Toast.push(socket, :warn, sentence)
      end

    {:noreply, news(new_socket)}
  end

  def handle_info({:form_saved, :create, %PackForm{}}, socket),
    do: {:noreply, saved(socket, gettext("Packed."))}

  def handle_info({:form_saved, :create, %FetchForm{} = given}, socket) do
    {tone, words} = ParcelWords.handed(given)
    new_socket = socket |> Toast.push(tone, words, ms: 9_000) |> news()
    {:noreply, new_socket}
  end

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp saved(socket, words), do: socket |> Toast.push(:ok, words) |> news()

  defp next("pack", order, _press, socket) do
    socket
    |> assign(packing: ParcelFields.pack(order), about: order)
    |> FormWindow.show(@ids.pack)
  end

  defp next("give", %{parcels: parcels} = order, _press, socket) do
    case Enum.find(parcels, &(&1.state == :packed)) do
      nil ->
        news(socket)

      parcel ->
        socket
        |> assign(fetching: ParcelFields.fetch(parcel, socket.assigns.current_user), about: order)
        |> FormWindow.show(@ids.fetch)
    end
  end

  defp next("hand_over", %{parcels: parcels}, _press, socket) do
    case Enum.filter(parcels, &(&1.state == :packed)) do
      [] -> news(socket)
      waiting -> hand_over(socket, waiting)
    end
  end

  defp next("arrive", %{parcels: parcels}, _press, %{assigns: %{current_user: user}} = socket) do
    {done, why} =
      ParcelMoves.each(:arrive, Enum.filter(parcels, &ParcelWords.on_the_road?/1), user)

    undo = [undo: {:parcel_undo, :not_arrived, Enum.map(done, & &1.id)}]

    socket
    |> said(done, why, fn _count -> gettext("The buyer has it.") end, undo)
    |> news()
  end

  defp next(step, order, _press, %{assigns: %{current_user: user}} = socket) do
    case ParcelMoves.on(order, step, user) do
      {:ok, words, _undo} ->
        socket |> Toast.push(:ok, words, undo: {:step_undo, order.id, step}) |> news()

      {:error, sentence} ->
        socket |> Toast.push(:warn, sentence) |> news()
    end
  end

  ## The words of the page

  defp sub(counts) do
    pack = counts["pick"] + counts["pack"]

    gettext(
      ".input {$waits :number}\n.input {$road :number}\n{{{$pack} to send, {$waits} packed, {$road} on the way.}}",
      pack: OrderWords.orders(pack),
      waits: counts["waits"],
      road: counts["road"]
    )
  end

  defp pack_words(true, count), do: gettext("Buy labels and pack {$count}", count: count)
  defp pack_words(false, count), do: gettext("Pack all {$count}", count: count)

  defp percent(nil), do: "–"
  defp percent(share), do: Localized.number(share / 100, format: :percent)

  defp views,
    do: [
      %{label: gettext("By order"), value: "orders"},
      %{label: gettext("Pick list"), value: "list"}
    ]
end
