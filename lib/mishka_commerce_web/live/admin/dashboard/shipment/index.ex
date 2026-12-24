# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Shipment.Index do
  @moduledoc """
  One parcel, `/admin/dashboard/commerce/shipments/:id` (#45): how far it is, what is in it, where it goes, its label, and what to do when something goes wrong.

  Everything on it is read and written in the parcel's own store, for a master on All stores too. A parcel of another store and one that never was are the same "not here". An
  address with the id of an order leads to its first parcel, or says why there is none.

  Who only packs sees the name and the address of the label, and no price, no email and no link to the order. What the page offers is
  `MishkaCommerceWeb.Parts.Delivery.ParcelDesk`.

  What asks a courier (prices, a label, news, a word about a parcel) runs beside the page, with its buttons still until it answers.

  ## Places

    * `commerce:shipment:actions` - a button of the header
    * `commerce:shipment:side` - a card of the narrow column, such as a proof of delivery

  Each part is given the parcel as its record. The band and the scans are tables, so they move by themselves as the courier says more.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.shipment")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, RecordPage, Windows}
  alias MishkaCommerce.{Amount, Delivery, Events, Failure}

  alias MishkaCommerce.Delivery.{
    Couriers,
    FetchForm,
    Follow,
    NumberForm,
    Resend,
    Shipment,
    Tracking,
    TrackingEvent
  }

  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerceWeb.{Components, ParcelPaperController, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Catalogue.Margin
  alias MishkaCommerceWeb.Parts.Delivery.{ParcelDesk, ParcelFields, ParcelMoves, ParcelWords}
  alias MishkaCommerceWeb.Parts.Orders.{OrderMoves, OrderWords}
  alias MishkaCommerceWeb.Shared.{FormWindow, IoPage, LiveSwitch, StoreName}
  alias MishkaGervaz.Messages
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @load [
    :lines,
    :scans,
    :goes_to,
    :number,
    :parts,
    :place,
    :pieces,
    :moves,
    :weight_unit,
    :order_state,
    :order_money,
    :done_by
  ]
  @ids %{
    way: "commerce-parcel-way",
    scans: "commerce-parcel-scans",
    number: "commerce-parcel-number",
    fetch: "commerce-parcel-fetch"
  }

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Parcel"),
        ids: @ids,
        parcel: nil,
        missing: :gone,
        busy: nil,
        offers: nil
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> LiveSwitch.tables(["shipments", "orders"], &heard/1)
      |> found(id)

    {:ok, new_socket}
  end

  defp found(%{assigns: %{current_user: user}} = socket, id) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         {:ok, parcel} <- read(id, user) do
      about(socket, parcel)
    else
      _not_here -> assign(socket, parcel: nil, missing: missing(id, user))
    end
  end

  defp read(id, %{site_id: nil} = master) do
    with {:error, _error} <- MishkaCommerce.master_get_parcel(id, actor: master, load: @load),
         do: :error
  end

  defp read(id, %{site_id: site_id} = user) do
    with {:error, _error} <-
           MishkaCommerce.get_parcel(id, actor: user, tenant: site_id, load: @load),
         do: :error
  end

  defp missing(id, user) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         [order] <- ParcelMoves.orders([id], user) do
      if order.picked_up, do: {:pickup, order.number}, else: {:not_packed, order.number}
    else
      _no_order_either -> :gone
    end
  end

  defp about(%{assigns: %{current_user: current}} = socket, %{site_id: site_id} = parcel) do
    user = if current.site_id, do: current, else: AdminSite.acting(current, site_id)

    assign(socket,
      parcel: parcel,
      user: user,
      desk: ParcelDesk.of(parcel, user),
      number: ParcelFields.number(parcel),
      fetch: ParcelFields.fetch(parcel, user),
      store: socket.assigns.all_sites && StoreName.of(site_id)
    )
  end

  defp heard(%{assigns: %{parcel: nil}} = socket), do: socket
  defp heard(socket), do: again(socket)

  defp again(%{assigns: %{parcel: %{id: id}}} = socket) do
    new_socket = found(socket, id)

    if new_socket.assigns.parcel,
      do: Enum.each([@ids.way, @ids.scans], &send_update(Table, id: &1, gervaz_refresh: true))

    new_socket
  end

  ## The buttons

  @impl true
  def handle_event(_event, _params, %{assigns: %{parcel: nil}} = socket), do: {:noreply, socket}

  def handle_event("ask_hand_over", _params, %{assigns: %{parcel: parcel}} = socket) do
    if ParcelMoves.mails?("shipped", parcel.site_id) do
      confirm = [
        title: gettext("Hand over {$parcel}?", parcel: ParcelWords.title(parcel)),
        body:
          gettext(
            "Only when the courier has it. The buyer gets the tracking number by email, so this cannot be taken back here."
          ),
        tone: :info,
        confirm_label: gettext("The courier has it")
      ]

      {:noreply, Ask.ask(socket, confirm, nil, &moved(&1, :hand_over, nil))}
    else
      {:noreply, moved(socket, :hand_over, :take_back)}
    end
  end

  def handle_event("ask_give", _params, socket),
    do: {:noreply, FormWindow.show(socket, @ids.fetch)}

  def handle_event("ask_arrive", _params, socket) do
    confirm = [
      title: gettext("Mark it as delivered?"),
      body: gettext("Use it when the buyer says it arrived, but the courier sent no last scan."),
      tone: :info,
      confirm_label: gettext("The buyer has it")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, &moved(&1, :arrive, :not_arrived))}
  end

  def handle_event("ask_open", _params, %{assigns: %{parcel: parcel}} = socket) do
    confirm = [
      title: gettext("Open this parcel again?"),
      body:
        if(parcel.label_ref,
          do:
            gettext(
              "Its items are to pack again. The label is paid already: ask the courier for the money back."
            ),
          else: gettext("Its items are to pack again.")
        ),
      tone: :warn,
      confirm_label: gettext("Open it")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, &moved(&1, :open, nil))}
  end

  def handle_event(
        "export",
        _params,
        %{assigns: %{parcel: %{id: id, site_id: site_id}}} = socket
      ),
      do: {:noreply, IoPage.export(socket, "parcels", site_id, [id])}

  def handle_event("ask_lost", _params, socket) do
    confirm = [
      title: gettext("Is this parcel lost?"),
      body: gettext("The order stays as it is. You can send the items again after it."),
      tone: :danger,
      confirm_label: gettext("It is lost")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, &moved(&1, :lose, nil))}
  end

  def handle_event("ask_back", _params, socket) do
    confirm = [
      title: gettext("Did this parcel come back?"),
      body:
        gettext(
          "Only when it is with you again. Its items do not go back on the shelf by themselves: look at them first."
        ),
      tone: :warn,
      confirm_label: gettext("It is here again")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, &moved(&1, :come_back, nil))}
  end

  def handle_event("ask_report", _params, socket) do
    confirm = [
      title: gettext("Report a problem with this parcel?"),
      body:
        gettext(
          "It is kept with the parcel and in the history of the order. This cannot be taken back."
        ),
      tone: :danger,
      confirm_label: gettext("Report"),
      reason: [
        label: gettext("What happened"),
        placeholder: gettext("Such as: it arrived broken"),
        required: true
      ]
    ]

    {:noreply, Ask.ask(socket, confirm, nil, "report", %{})}
  end

  def handle_event("report", %{"reason" => "" <> why}, socket),
    do: {:noreply, told(socket, :report, %{words: why})}

  def handle_event("ask_courier", _params, socket),
    do: {:noreply, told(socket, :ask_courier, %{})}

  def handle_event("refresh", _params, %{assigns: %{parcel: parcel}} = socket) do
    look = fn ->
      with {:ok, scans} <- Couriers.scans(parcel), do: Tracking.write(parcel, scans)
    end

    {:noreply, beside(socket, :refresh, look)}
  end

  def handle_event("offers", _params, %{assigns: %{parcel: parcel}} = socket),
    do: {:noreply, beside(socket, :offers, fn -> {:ok, Couriers.offers(parcel)} end)}

  def handle_event("buy", %{"at" => at}, %{assigns: %{offers: %{offers: offers}}} = socket) do
    with {place, ""} <- Integer.parse(at),
         true <- place >= 0,
         %{} = offer <- Enum.at(offers, place) do
      confirm = [
        title: gettext("Buy this label?"),
        body:
          offer_words(offer, :cost in socket.assigns.desk.can) <>
            " " <> gettext("This cannot be taken back here."),
        tone: :info,
        confirm_label: gettext("Buy the label")
      ]

      {:noreply, Ask.ask(socket, confirm, nil, &bought(&1, offer))}
    else
      _no_offer -> {:noreply, again(socket)}
    end
  end

  def handle_event("settle", _params, socket), do: {:noreply, moved(socket, :settle, nil)}

  def handle_event("mail_again", _params, %{assigns: %{desk: %{letter: %{id: id}}}} = socket) do
    case MishkaCommerce.send_letter_again(%{letter_id: id}, as(socket)) do
      {:ok, _letter} ->
        {:noreply, tells(socket, :ok, gettext("The email goes to the buyer again."))}

      {:error, error} ->
        {:noreply, tells(socket, :error, OrderMoves.refused(error))}
    end
  end

  def handle_event("ask_resend", _params, %{assigns: %{parcel: parcel}} = socket) do
    confirm = [
      title: gettext("Send the items again?"),
      body:
        gettext(
          "A new order with the same {$items} is made for the same buyer. It costs them nothing, and it waits to be packed.",
          items: OrderWords.items(parcel.pieces)
        ),
      tone: :info,
      confirm_label: gettext("Make the order")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, &resent/1)}
  end

  def handle_event("commerce_part", %{"key" => key} = params, socket),
    do: {:noreply, Slots.handle(Events.shipment_actions(), key, socket, params)}

  def handle_event(_another, _params, socket), do: {:noreply, again(socket)}

  ## What it does

  defp moved(%{assigns: %{parcel: parcel, user: user}} = socket, action, undone_by) do
    case ParcelMoves.act(action, parcel, %{}, user) do
      {:ok, _parcel} ->
        undo = if undone_by, do: [undo: {:parcel_undo, undone_by, [parcel.id]}], else: []
        tells(socket, :ok, done(action), undo)

      {:error, sentence} ->
        tells(socket, :warn, sentence, ms: 9_000)
    end
  end

  defp done(:hand_over), do: gettext("The courier has it.")
  defp done(:arrive), do: gettext("The buyer has it.")
  defp done(:open), do: gettext("Opened. Its items are to pack again.")
  defp done(:lose), do: gettext("Marked as lost.")
  defp done(:come_back), do: gettext("Marked as back with you.")
  defp done(:settle), do: gettext("Its items are off the shelf now.")

  defp told(%{assigns: %{parcel: parcel, user: user}} = socket, action, facts),
    do: beside(socket, action, fn -> ParcelMoves.act(action, parcel, facts, user) end)

  defp bought(%{assigns: %{parcel: parcel, user: user}} = socket, offer) do
    facts = %{from: offer.carrier, service: offer.service, ref: offer.ref}
    beside(socket, :label, fn -> ParcelMoves.act(:buy_label, parcel, facts, user) end)
  end

  defp resent(%{assigns: %{parcel: parcel}} = socket) do
    case Resend.make(parcel, as(socket)) do
      {:ok, order} ->
        tells(
          socket,
          :ok,
          gettext("{$number} is made. It costs the buyer nothing.", number: order.number),
          undo: {:resent, order.id},
          ms: 9_000
        )

      {:error, "" <> sentence} ->
        tells(socket, :error, sentence, ms: 9_000)

      {:error, error} ->
        tells(socket, :error, OrderMoves.refused(error), ms: 9_000)
    end
  end

  defp beside(%{assigns: %{busy: nil}} = socket, what, run),
    do: socket |> assign(:busy, what) |> Messages.start_async(:asked, run)

  defp beside(socket, _what, _run),
    do: Toast.push(socket, :info, gettext("One moment, the last press is still running."))

  @impl true
  def handle_async(:asked, {:ok, answer}, %{assigns: %{busy: what}} = socket) do
    new_socket = socket |> assign(:busy, nil) |> answered(what, answer)
    {:noreply, new_socket}
  end

  def handle_async(:asked, {:exit, reason}, socket) do
    Failure.log("a press on a parcel did not end", :exit, reason, [])

    new_socket =
      socket
      |> assign(:busy, nil)
      |> tells(:error, gettext("Something went wrong. Look at the parcel before you try again."))

    {:noreply, new_socket}
  end

  defp answered(socket, :offers, {:ok, offers}), do: assign(socket, :offers, offers)

  defp answered(%{assigns: %{parcel: %{scans: before}}} = socket, :refresh, {:ok, _count}) do
    %{assigns: %{parcel: %{scans: now}}} = new_socket = again(socket)

    words =
      if length(now) > length(before),
        do: gettext("There is news of it."),
        else: gettext("Nothing new since the last scan.")

    Toast.push(new_socket, :info, words)
  end

  defp answered(socket, :label, {:ok, _parcel}),
    do:
      socket |> assign(:offers, nil) |> tells(:ok, gettext("The label is bought. Print it now."))

  defp answered(socket, :ask_courier, {:ok, _parcel}),
    do: tells(socket, :ok, gettext("It is written down that the courier was asked."))

  defp answered(socket, :report, {:ok, _parcel}),
    do: tells(socket, :ok, gettext("The problem is written down."))

  defp answered(socket, _what, {:error, "" <> sentence}),
    do: tells(socket, :error, sentence, ms: 9_000)

  defp answered(socket, _what, {:error, error}),
    do: tells(socket, :error, OrderMoves.refused(error), ms: 9_000)

  @impl true
  def handle_info(
        {:commerce, "shipments", _moment, %{id: id}} = message,
        %{assigns: %{parcel: %{id: id}}} = socket
      ),
      do: {:noreply, LivePage.heard_row(socket, message, %{}, &heard/1)}

  def handle_info(
        {:commerce, "orders", _moment, %{id: id}} = message,
        %{assigns: %{parcel: %{order_id: id}}} = socket
      ),
      do: {:noreply, LivePage.heard_row(socket, message, %{}, &heard/1)}

  def handle_info({:commerce, _area, _moment, _about}, socket), do: {:noreply, socket}

  def handle_info({:form_saved, :create, %NumberForm{}}, socket),
    do: {:noreply, tells(socket, :ok, gettext("The number is saved."))}

  def handle_info({:form_saved, :create, %FetchForm{} = given}, socket) do
    {tone, words} = ParcelWords.handed(given)
    {:noreply, tells(socket, tone, words, ms: 9_000)}
  end

  def handle_info({:toast_undo, {:parcel_undo, action, ids}}, socket) do
    new_socket = socket |> ParcelMoves.undo(action, ids) |> again()
    {:noreply, new_socket}
  end

  def handle_info(
        {:toast_undo, {:resent, id}},
        %{assigns: %{parcel: %{site_id: site_id}}} = socket
      ) do
    with %{} = order <- Follow.order(id, site_id),
         {:ok, _order} <- MishkaCommerce.cancel_order(order, %{}, as(socket)) do
      {:noreply, tells(socket, :info, gettext("Taken back. That order is canceled."))}
    else
      nil -> {:noreply, again(socket)}
      {:error, error} -> {:noreply, tells(socket, :warn, OrderMoves.refused(error))}
    end
  end

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp tells(socket, tone, words, opts \\ []),
    do: socket |> again() |> Toast.push(tone, words, opts)

  defp as(%{assigns: %{user: user, parcel: %{site_id: site_id}}}),
    do: [tenant: site_id, actor: user]

  ## The words of the page

  defp missing_title({:pickup, number}),
    do: gettext("No parcel yet for {$number}", number: number)

  defp missing_title({:not_packed, number}),
    do: gettext("No parcel yet for {$number}", number: number)

  defp missing_title(:gone), do: gettext("This parcel is not here")

  defp missing_text({:pickup, _number}),
    do: gettext("The buyer picks this order up. It gets its code once it is packed.")

  defp missing_text({:not_packed, _number}),
    do: gettext("The order is not packed. It has a parcel as soon as somebody packs it.")

  defp missing_text(:gone),
    do: gettext("The link may be old, or the parcel belongs to another store.")

  defp in_the_box(parcel) do
    if parcel.weight_grams,
      do:
        gettext("{$items}, {$weight} with the box.",
          items: OrderWords.items(parcel.pieces),
          weight: Margin.weight(parcel.weight_grams, parcel.weight_unit)
        ),
      else: OrderWords.items(parcel.pieces)
  end

  defp offer_words(offer, cost?) do
    [offer.carrier_name, offer.name, offer.takes, cost? && Amount.words(offer.price)]
    |> Enum.filter(&(is_binary(&1) and &1 != ""))
    |> Enum.join(", ")
  end

  defp silent_since(%{seen_at: nil}), do: gettext("The courier said nothing of it yet")

  defp silent_since(%{seen_at: at, site_id: site_id}) do
    gettext("Nothing was heard of it since {$day}",
      day: at |> TimeZones.at(site_id) |> Localized.date()
    )
  end

  defp cost(%{label_cost: %Money{} = cost}), do: Amount.words(cost)
  defp cost(_hidden_or_none), do: nil

  defp papers(parcel) do
    if parcel.label_ref && Delivery.on?(:slip_with_label, parcel.site_id),
      do: gettext("Print the slip too"),
      else: gettext("Print the papers")
  end
end
