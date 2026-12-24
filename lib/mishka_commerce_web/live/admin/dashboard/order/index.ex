# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Order.Index do
  @moduledoc """
  One order, `/admin/dashboard/commerce/orders/:id` (#27): what to do next, what was bought, its money, its parcel, its buyer and what
  happened to it.

  Everything on it is read and written in the order's own store, for a master on All stores too. An order of another store, and one
  that never was, is the same "not here". What the person sees and may press is `MishkaCommerceWeb.Parts.Orders.Desk`, and what waits
  most is `MishkaCommerceWeb.Parts.Orders.OrderBanner`.

  What asks a payment provider (a refund, a cancel, a change that gives back, a payment link) runs beside the page, with its buttons
  still until it answers. Each is asked with its amount first.

  ## Two people at one order

  The page reads the order again when anybody changes it. A press on what is not so any more changes nothing and says it. A change
  of the lines or of the address is of the version the person saw.

  ## Places

    * `commerce:order:actions` - a button of the header
    * `commerce:order:steps` - a step of the flow (`MishkaCommerce.Plugin.FlowStep`)
    * `commerce:order:main` - a card of the wide column
    * `commerce:order:timeline` - its own events, under what happened
    * `commerce:order:documents` - a paper of the order (`MishkaCommerce.Plugin.OrderDocument`)
    * `commerce:order:side` - a card of the narrow column
    * `commerce:order:risk` - what it knows of the risk, in the card of the payment

  Each part is given the order, with its lines, as its record.

  Its parcels stand in the card Delivery for who may see them, each a link to its own page. The buttons of the order move all of them at once
  (`MishkaCommerce.Delivery.Bring`).

  What the buyer sends back stands in the card Returns for who answers returns, each a link to its own page, with a form for what they asked for by
  phone or in the shop (`MishkaCommerce.Returns.AskForm`).
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.order")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias Ash.Error.Query.NotFound
  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, RecordPage, Windows}
  alias MishkaCommerce.{Amount, Events, Failure, Pay}
  alias MishkaCommerce.Buyers.Helpers
  alias MishkaCommerce.Custom.FieldsForm
  alias MishkaCommerce.Helpers.{Bidi, Shapes, TimeZones}

  alias MishkaCommerce.Orders.{
    Bill,
    ChangeForm,
    Changing,
    OrderEvent,
    Paying,
    PlaceForm,
    RefundForm
  }

  alias MishkaCommerce.Returns.AskForm
  alias MishkaCommerceWeb.{Components, Design, PackingSlipController, Slots, UIAdapter}

  alias MishkaCommerceWeb.Parts.Orders.{
    Desk,
    OrderBanner,
    OrderForms,
    OrderMoves,
    OrderRow,
    OrderWords
  }

  alias MishkaCommerceWeb.Parts.Custom.FieldsCard
  alias MishkaCommerceWeb.Parts.Delivery.ParcelWords
  alias MishkaCommerceWeb.Parts.Pay.NeedsRow
  alias MishkaCommerceWeb.Parts.Returns.{ReturnFields, ReturnWords}
  alias MishkaCommerceWeb.Shared.{FormWindow, LiveSwitch, Refusal, StoreHost, StoreName}
  alias MishkaGervaz.Messages
  alias MishkaGervaz.Table.Web.Live
  alias MishkaGervaz.Toast

  @load [:lines, :step_label, :picked_up]
  @parcel [:goes_to, :number, :parts, :place, :pieces, :moves, :weight_unit]
  @history "commerce-order-history"
  @notes "commerce-order-notes"
  @windows %{
    refund: "commerce-order-refund",
    change: "commerce-order-change",
    place: "commerce-order-place",
    note: "commerce-order-note",
    back: "commerce-order-back"
  }

  @acts ~w(step release risk_fine ask_hold hold ask_cancel cancel ask_go_on go_on ask_came ask_too_much payment_link
           ask_give_back)

  @impl true
  def mount(%{"id" => id} = params, _session, socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Order"),
        id: id,
        order: nil,
        busy: nil,
        link: nil,
        history: @history,
        notes: @notes,
        windows: @windows
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> LiveSwitch.tables(["orders", "payments", "shipments", "returns"], &heard/1)
      |> found(id)
      |> asked_for(params)

    {:ok, new_socket}
  end

  defp asked_for(%{assigns: %{desk: %{can: %{link: true}}}} = socket, %{"pay" => "link"}),
    do: if(connected?(socket), do: linked(socket), else: socket)

  defp asked_for(socket, _params), do: socket

  defp found(%{assigns: %{current_user: user}} = socket, id) do
    case read(user, Ecto.UUID.cast(id)) do
      {:ok, order} -> about(socket, order)
      not_here -> socket |> assign(:order, nil) |> tap(fn _socket -> unread(not_here) end)
    end
  end

  defp read(_user, :error), do: :error

  defp read(%{site_id: nil} = master, {:ok, id}),
    do: MishkaCommerce.master_get_order(id, actor: master, load: @load)

  defp read(%{site_id: site_id} = user, {:ok, id}),
    do: MishkaCommerce.get_order(id, actor: user, tenant: site_id, load: @load)

  defp unread(:error), do: :ok
  defp unread({:error, %{errors: [%NotFound{} | _none]}}), do: :ok

  defp unread({:error, error}),
    do: Failure.log("an order was not read for its page", :error, error, [])

  defp about(%{assigns: %{current_user: current}} = socket, %{site_id: site_id} = order) do
    user = if current.site_id, do: current, else: AdminSite.acting(current, site_id)
    order = %{order | lines: Enum.sort_by(order.lines, & &1.position)}
    desk = Desk.of(order, user)

    socket
    |> assign(
      order: order,
      user: user,
      desk: desk,
      banner: OrderBanner.of(order, desk),
      buyer: if(desk.can.customer, do: Desk.buyer(order)),
      parcels: parcels(order, user),
      returns: returns(order, user),
      back: if(OrderMoves.may?(user, :return), do: ReturnFields.ask(order)),
      store: socket.assigns.all_sites && StoreName.of(site_id),
      zone: TimeZones.of(site_id)
    )
    |> assign_new(:press, fn -> Ash.UUID.generate() end)
    |> handed()
  end

  defp parcels(%{id: id, site_id: site_id}, user) do
    case MishkaCommerce.parcels_of_order(id, actor: user, tenant: site_id, load: @parcel) do
      {:ok, parcels} -> Enum.reject(parcels, &(&1.state == :opened))
      {:error, _not_theirs} -> []
    end
  end

  defp returns(%{id: id, site_id: site_id}, user) do
    case MishkaCommerce.returns_of_order(id, actor: user, tenant: site_id, load: [:lines]) do
      {:ok, returns} -> returns
      {:error, _not_theirs} -> []
    end
  end

  defp handed(%{assigns: %{order: order, desk: desk}} = socket) do
    about = %{order_id: order.id, site_id: order.site_id, seen: order.version}
    taxed? = (desk.can.change or desk.can.place) and OrderForms.taxed_again?(order)

    assign(socket,
      note: %{order_id: order.id},
      refund:
        Map.merge(about, %{
          currency: to_string(order.total.currency),
          left: desk.money.left,
          amount: desk.money.left
        }),
      change:
        Map.merge(about, %{
          lines: for(line <- order.lines, do: {line_label(line), line.id}),
          units: Map.new(order.lines, &{&1.id, &1.quantity}),
          deliveries: if(desk.can.change, do: deliveries(order), else: []),
          taxed?: taxed?
        }),
      place: about |> Map.merge(place(order)) |> Map.put(:taxed?, taxed?)
    )
  end

  defp place(%{ship_to: ship_to}) do
    for name <- [:country, :name, :line1, :line2, :postcode, :city, :region, :phone],
        value = Shapes.at(ship_to, name),
        into: %{},
        do: {name, value}
  end

  defp deliveries(%{ship_to: nil}), do: []

  defp deliveries(order) do
    order.lines
    |> Bill.offers(Shapes.to_atoms(order.ship_to), order.site_id)
    |> Enum.map(&{Bidi.dotted([&1.name, Amount.words(&1.price)]), &1.key})
  end

  defp heard(%{assigns: %{order: nil}} = socket), do: socket
  defp heard(%{assigns: %{order: %{id: id}}} = socket), do: again(socket, id)

  defp again(%{assigns: %{order: %{id: id}}} = socket), do: again(socket, id)

  defp again(socket, id) do
    new_socket = found(socket, id)

    if new_socket.assigns.order,
      do: Enum.each([@history, @notes], &send_update(Live, id: &1, gervaz_refresh: true))

    new_socket
  end

  ## The buttons

  @impl true
  def handle_event(_event, _params, %{assigns: %{order: nil}} = socket), do: {:noreply, socket}

  def handle_event(event, params, %{assigns: %{order: %{id: id}}} = socket)
      when event in @acts and
             (not is_map_key(params, "order") or :erlang.map_get("order", params) != id),
      do: {:noreply, stale(socket)}

  def handle_event("step", %{"to" => "delivered"}, %{assigns: %{order: order}} = socket) do
    confirm = [
      title: gettext("Mark {$number} as delivered?", number: order.number),
      body: gettext("Only when the buyer has it. The order is done then."),
      tone: :info,
      confirm_label: gettext("Yes, they have it")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, &moved(&1, "delivered"))}
  end

  def handle_event("step", %{"to" => to}, socket) when is_binary(to),
    do: {:noreply, moved(socket, to)}

  def handle_event("release", _params, %{assigns: %{order: order, user: user}} = socket),
    do: {:noreply, said(socket, OrderMoves.release(order, user))}

  def handle_event("risk_fine", _params, %{assigns: %{order: order, user: user}} = socket),
    do: {:noreply, said(socket, OrderMoves.fine(order, user))}

  def handle_event("ask_hold", _params, %{assigns: %{order: order}} = socket) do
    confirm = [
      title: gettext("Put {$number} on hold?", number: order.number),
      body: gettext("Nobody can pack or send it until somebody releases it."),
      tone: :warn,
      confirm_label: gettext("Put on hold"),
      reason: [
        label: gettext("Why, for your team"),
        placeholder: gettext("Such as: the buyer asked to wait until Monday"),
        required: true
      ]
    ]

    {:noreply, Ask.ask(socket, confirm, nil, "hold", held_by(socket))}
  end

  def handle_event("hold", %{"reason" => why}, %{assigns: %{order: order, user: user}} = socket)
      when is_binary(why),
      do: {:noreply, said(socket, OrderMoves.hold(order, why, user))}

  def handle_event("ask_cancel", _params, %{assigns: %{desk: %{can: %{cancel: how}}}} = socket)
      when how != nil,
      do:
        {:noreply,
         Ask.ask(
           socket,
           cancel_question(socket.assigns),
           nil,
           "cancel",
           held_by(socket, how, all_money(socket.assigns.desk.money))
         )}

  def handle_event("cancel", %{"reason" => why} = asked, %{assigns: %{desk: desk}} = socket)
      when is_binary(why) do
    how = desk.can.cancel

    if how && Map.take(asked, ["how", "money"]) == said_then(how, all_money(desk.money)),
      do: {:noreply, canceled(socket, how, if(why != "", do: why))},
      else: {:noreply, moved_on(socket)}
  end

  def handle_event("ask_go_on", _params, %{assigns: %{order: order, desk: desk}} = socket) do
    confirm = [
      title:
        gettext("Let {$number} go on without {$missing}?",
          number: order.number,
          missing: Amount.words(desk.money.missing)
        ),
      body:
        OrderWords.once_paid(order) <>
          " " <> gettext("Your name and the missing amount are kept in its history."),
      tone: :warn,
      confirm_label: gettext("Let it go on"),
      reason: [
        label: gettext("Why, for your books"),
        placeholder: gettext("Such as: they pay the rest at the shop"),
        required: false
      ]
    ]

    {:noreply,
     Ask.ask(socket, confirm, nil, "go_on", held_by(socket, :go_on, desk.money.missing))}
  end

  def handle_event("go_on", %{"reason" => why} = asked, %{assigns: assigns} = socket) do
    %{order: order, desk: desk} = assigns

    if Map.take(asked, ["how", "money"]) == said_then(:go_on, desk.money.missing) do
      done = MishkaCommerce.let_order_go_on(order, %{why: why}, as(socket))

      words =
        "{$number} goes on."
        |> gettext(number: order.number)
        |> OrderWords.let_through(order)

      {:noreply, answered(socket, done, words)}
    else
      {:noreply, moved_on(socket)}
    end
  end

  def handle_event("ask_came", _params, %{assigns: %{order: order, desk: desk}} = socket) do
    confirm = [
      title: gettext("Is {$amount} there?", amount: Amount.words(desk.money.missing)),
      body:
        gettext(
          "Look at your bank account or your till first. {$number} counts as paid then. This cannot be taken back.",
          number: order.number
        ),
      tone: :warn,
      confirm_label: gettext("Yes, it is there")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, &came(&1, desk.money.missing))}
  end

  def handle_event(
        "ask_too_much",
        _params,
        %{assigns: %{desk: %{money: %{too_much: money}}}} = socket
      ),
      do: {:noreply, ask_refund(socket, money, gettext("Paid more than it costs"))}

  def handle_event("payment_link", _params, socket), do: {:noreply, linked(socket)}
  def handle_event("close_link", _params, socket), do: {:noreply, assign(socket, :link, nil)}

  def handle_event("ask_give_back", %{"id" => id}, %{assigns: %{desk: %{late: late}}} = socket) do
    case Enum.find(late, &(&1.id == id)) do
      nil ->
        {:noreply, again(socket)}

      payment ->
        amount = Pay.amount(payment)

        confirm = [
          title: gettext("Give {$amount} back?", amount: Amount.words(amount)),
          body:
            gettext(
              "It goes back the way the buyer paid it, all of it. This cannot be taken back."
            ),
          tone: :warn,
          confirm_label: gettext("Give it back")
        ]

        {:noreply, Ask.ask(socket, confirm, nil, &gave_back(&1, payment))}
    end
  end

  def handle_event("commerce_part", %{"key" => key} = params, socket),
    do: {:noreply, Slots.handle(Events.order_actions(), key, socket, params)}

  def handle_event(_another, _params, socket), do: {:noreply, again(socket)}

  defp held_by(%{assigns: %{order: %{id: id}}}), do: %{"order" => id}

  defp held_by(socket, how, money),
    do: socket |> held_by() |> Map.merge(said_then(how, money))

  defp said_then(how, money), do: %{"how" => to_string(how), "money" => Amount.words(money)}

  defp all_money(%{left: left, held: held}), do: Money.add!(left, held)

  defp stale(socket) do
    words = gettext("Nothing was done: that button was of another order. Look, and press again.")
    tells(socket, :warn, words, ms: 9_000)
  end

  defp moved_on(socket) do
    words =
      gettext(
        "Nothing was done: the money of this order changed meanwhile. Look, and press again."
      )

    tells(socket, :warn, words, ms: 9_000)
  end

  defp moved(%{assigns: %{order: order, user: user}} = socket, to),
    do: said(socket, OrderMoves.step(order, to, user))

  defp cancel_question(%{order: order, desk: %{can: %{cancel: how}, money: money}}) do
    amount = money |> all_money() |> Amount.words()

    [
      title:
        if(how == :refund,
          do:
            gettext("Cancel {$number} and refund {$amount}?",
              number: order.number,
              amount: amount
            ),
          else: gettext("Cancel {$number}?", number: order.number)
        ),
      body: cancel_words(order, how, money),
      tone: :danger,
      confirm_label:
        if(how == :refund, do: gettext("Cancel and refund"), else: gettext("Cancel the order")),
      reason: [
        label: gettext("Why, for your team"),
        placeholder: gettext("Such as: the buyer changed their mind"),
        required: false
      ]
    ]
  end

  defp cancel_words(order, how, money) do
    [
      how == :refund && money.by_hand &&
        gettext("A part was paid by hand: hand that back to the buyer yourself."),
      Money.positive?(order.credit) && gettext("The store credit they used is theirs again."),
      gettext("Its items are for sale again."),
      gettext("This cannot be taken back.")
    ]
    |> Enum.filter(& &1)
    |> Enum.join(" ")
  end

  ## What asks a provider runs beside the page

  defp canceled(%{assigns: %{order: order, user: user}} = socket, how, why) do
    opts = [tenant: order.site_id, actor: user]

    beside(socket, :cancel, fn ->
      if how == :refund,
        do: MishkaCommerce.cancel_and_refund_order(order.id, %{why: why}, opts),
        else: MishkaCommerce.cancel_order(order, %{end_reason: why}, opts)
    end)
  end

  defp ask_refund(%{assigns: %{order: order, desk: desk}} = socket, money, why) do
    by_hand =
      if desk.money.by_hand,
        do: gettext("It was paid by hand, so hand the money to the buyer yourself.") <> " ",
        else: ""

    confirm = [
      title:
        gettext("Give {$amount} of {$number} back?",
          amount: Amount.words(money),
          number: order.number
        ),
      body: by_hand <> gettext("A refund cannot be taken back. A new charge is a new order."),
      tone: :warn,
      confirm_label: gettext("Give {$amount} back", amount: Amount.words(money))
    ]

    Ask.ask(socket, confirm, nil, &refunded(&1, money, why))
  end

  defp refunded(%{assigns: %{order: order, user: user, press: press}} = socket, money, why) do
    beside(socket, {:refund, money, socket.assigns.desk.money.by_hand}, fn ->
      MishkaCommerce.give_order_money_back(
        order.id,
        press,
        %{amount: money, why: why},
        tenant: order.site_id,
        actor: user
      )
    end)
  end

  defp came(%{assigns: %{order: order, user: user, desk: desk}} = socket, asked) do
    if Amount.same?(desk.money.missing, asked),
      do: beside(socket, :came, fn -> Paying.came(order, tenant: order.site_id, actor: user) end),
      else: moved_on(socket)
  end

  defp gave_back(%{assigns: %{order: order, user: user}} = socket, payment) do
    beside(socket, :give_back, fn ->
      Pay.give_back(payment, tenant: order.site_id, actor: user)
    end)
  end

  defp linked(%{assigns: %{desk: %{can: %{link: true}}, order: order}} = socket) do
    beside(socket, :link, fn ->
      case Paying.ways(order, :link) do
        [way | _others] ->
          Paying.link(order, way.key, home(order.site_id))

        [] ->
          {:error,
           gettext("The store has no way to pay on a page. Turn one on under Payments first.")}
      end
    end)
  end

  defp linked(socket), do: again(socket)

  defp home(site_id), do: "https://#{StoreHost.of(site_id)}/"

  defp changed(%{assigns: %{order: order, user: user}} = socket, asked) do
    beside(socket, :change, fn ->
      Changing.change(order, asked, tenant: order.site_id, actor: user)
    end)
  end

  defp beside(%{assigns: %{busy: nil}} = socket, what, run) do
    socket
    |> assign(:busy, what)
    |> Messages.start_async(:pressed, run)
  end

  defp beside(socket, _what, _run),
    do: Toast.push(socket, :info, gettext("One moment, the last press is still running."))

  @impl true
  def handle_async(:pressed, {:ok, answer}, %{assigns: %{busy: what}} = socket) do
    new_socket =
      socket
      |> assign(busy: nil, press: Ash.UUID.generate())
      |> done(what, answer)

    {:noreply, new_socket}
  end

  def handle_async(:pressed, {:exit, reason}, socket) do
    Failure.log("a press on an order did not end", :exit, reason, [])

    words =
      gettext(
        "Something went wrong. Look at the money and the history below before you try again."
      )

    new_socket = socket |> assign(:busy, nil) |> tells(:error, words)
    {:noreply, new_socket}
  end

  defp done(socket, :link, {:ok, %{url: url}}), do: assign(socket, :link, url)

  defp done(socket, :change, {:ok, %{order: order} = changed}) do
    {tone, words} = change_words(order, changed)
    tells(socket, tone, words, ms: 9_000)
  end

  defp done(socket, what, {:ok, _done}),
    do: tells(socket, :ok, done_words(what, socket.assigns.order))

  defp done(socket, _what, {refused, "" <> sentence}) when refused in [:error, :refuse, :untaxed],
    do: tells(socket, :error, sentence, ms: 12_000)

  defp done(socket, _what, {:error, error}),
    do: tells(socket, :error, OrderMoves.refused(error), ms: 12_000)

  defp done_words({:refund, money, true}, _order),
    do:
      gettext("{$amount} is written as given back. Hand it to the buyer yourself.",
        amount: Amount.words(money)
      )

  defp done_words({:refund, money, _by_card}, _order),
    do:
      gettext("{$amount} goes back to the buyer. A card shows it in a few days.",
        amount: Amount.words(money)
      )

  defp done_words(:cancel, %{number: number}),
    do: gettext("{$number} is canceled. Its items are for sale again.", number: number)

  defp done_words(:came, %{number: number} = order),
    do: "{$number} is paid." |> gettext(number: number) |> OrderWords.let_through(order)

  defp done_words(:give_back, _order), do: gettext("The money goes back to the buyer.")

  defp change_words(order, %{trouble: "" <> trouble}),
    do:
      {:warn,
       gettext("{$number} is changed. But: {$trouble}", number: order.number, trouble: trouble)}

  defp change_words(order, %{gave_back: %{} = money}),
    do:
      {:ok,
       gettext("{$number} is changed. {$amount} goes back to the buyer.",
         number: order.number,
         amount: Amount.words(money)
       )}

  defp change_words(%{payment_state: :part_paid} = order, _changed),
    do:
      {:ok,
       gettext("{$number} is changed. It costs more now: send the buyer a link to pay the rest.",
         number: order.number
       )}

  defp change_words(order, _changed),
    do: {:ok, gettext("{$number} is changed.", number: order.number)}

  ## What the forms and the others tell the page

  @impl true
  def handle_info({:commerce, _area, _moment, _about}, %{assigns: %{order: nil}} = socket),
    do: {:noreply, socket}

  def handle_info(
        {:commerce, "orders", _moment, %{id: id}} = message,
        %{assigns: %{order: %{id: id}}} = socket
      ),
      do: {:noreply, LivePage.heard_row(socket, message, %{}, &heard/1)}

  def handle_info(
        {:commerce, "shipments", _moment, %{site_id: site_id}} = message,
        %{assigns: %{order: %{site_id: site_id}}} = socket
      ),
      do: {:noreply, LivePage.heard_row(socket, message, %{}, &heard/1)}

  def handle_info(
        {:commerce, "returns", _moment, %{site_id: site_id}} = message,
        %{assigns: %{order: %{site_id: site_id}}} = socket
      ),
      do: {:noreply, LivePage.heard_row(socket, message, %{}, &heard/1)}

  def handle_info(
        {:commerce, "payments", _moment, %{site_id: site_id}} = message,
        %{assigns: %{order: %{site_id: site_id}}} = socket
      ),
      do: {:noreply, LivePage.heard_row(socket, message, %{}, &heard/1)}

  def handle_info({:form_saved, _mode, %{order_id: of}}, %{assigns: %{order: %{id: id}}} = socket)
      when of != id,
      do: {:noreply, stale(socket)}

  def handle_info({:form_saved, _mode, %AskForm{made_id: id}}, socket),
    do: {:noreply, push_navigate(socket, to: ReturnWords.path(id))}

  def handle_info({:form_saved, _mode, %FieldsForm{}}, socket),
    do: {:noreply, tells(socket, :ok, gettext("The custom fields are saved."))}

  def handle_info({:form_saved, _mode, %OrderEvent{}}, socket),
    do: {:noreply, tells(socket, :ok, gettext("The note is saved."))}

  def handle_info({:form_saved, _mode, %RefundForm{amount: money, why: why}}, socket),
    do: {:noreply, ask_refund(socket, money, why)}

  def handle_info({:form_saved, _mode, %form{asked: asked, more: more}}, socket)
      when form in [ChangeForm, PlaceForm],
      do: {:noreply, ask_change(socket, form, asked, more)}

  def handle_info({:toast_undo, undo}, %{assigns: %{order: order, user: user}} = socket) do
    case OrderMoves.take_back(undo, order, user) do
      :ok ->
        {:noreply, tells(socket, :info, gettext("It is as it was before."))}

      {:error, words} ->
        {:noreply, tells(socket, :error, words)}
    end
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  defp ask_change(%{assigns: %{order: order}} = socket, form, asked, more) do
    confirm = [
      title:
        if(form == PlaceForm,
          do: gettext("Send {$number} to this address?", number: order.number),
          else: gettext("Change {$number} like this?", number: order.number)
        ),
      body: cost_words(order, more),
      tone: if(Money.zero?(more), do: :info, else: :warn),
      confirm_label: gettext("Change it")
    ]

    Ask.ask(socket, confirm, nil, &changed(&1, asked))
  end

  defp cost_words(%{total: total, paid: paid}, more) do
    now = Amount.words(Money.add!(total, more))

    cond do
      Money.zero?(more) ->
        gettext("It costs the same.")

      Money.zero?(paid) ->
        gettext("It costs {$total} then, in place of {$before}. Nothing is paid yet.",
          total: now,
          before: Amount.words(total)
        )

      Money.positive?(more) ->
        gettext(
          "It costs {$total} then, {$more} more. The order waits until the buyer paid that: you get a link to send them.",
          total: now,
          more: Amount.words(more)
        )

      true ->
        gettext(
          "It costs {$total} then, {$less} less. That goes back to the buyer at once. A refund cannot be taken back.",
          total: now,
          less: Amount.words(Money.abs(more))
        )
    end
  end

  defp tells(socket, tone, words, opts \\ []),
    do: socket |> again() |> Toast.push(tone, words, opts)

  defp said(socket, {:ok, words, opts}),
    do: tells(socket, :ok, words, opts)

  defp said(socket, {:error, words}), do: tells(socket, :error, words)

  defp answered(socket, {:ok, _done}, words), do: tells(socket, :ok, words)

  defp answered(socket, {:error, error}, _words),
    do: tells(socket, :error, Refusal.sentence(error))

  defp as(%{assigns: %{user: user, order: %{site_id: site_id}}}),
    do: [actor: user, tenant: site_id]

  ## The words of the page

  defp under(order, zone) do
    Bidi.dotted([
      OrderWords.buyer(order),
      OrderWords.items(Enum.sum_by(order.lines, & &1.quantity)),
      Amount.words(order.total),
      gettext("placed on {$day}", day: moment(order.placed_at, zone)),
      if(order.channel == :admin, do: gettext("made by your team")),
      OrderWords.sent(order)
    ])
  end

  defp moment(at, zone), do: at |> DateTime.shift_zone!(zone) |> Localized.datetime(:yMMMdHm)

  defp stops(steps),
    do: for(step <- steps, do: Map.put(step, :note, step.at && Localized.ago(step.at)))

  defp line_label(line) do
    Bidi.dotted(
      [
        line.name,
        line.variant_name != "" && line.variant_name,
        line.sku
      ]
      |> Enum.filter(&is_binary/1)
    )
  end

  defp off(%{discount: discount}) do
    if Money.positive?(discount), do: gettext("{$amount} off", amount: Amount.words(discount))
  end

  defp each(line),
    do: gettext("{$count} × {$price}", count: line.quantity, price: Amount.words(line.unit))

  defp bill(order) do
    [
      {gettext("Items"), Amount.words(order.items), true},
      {discount(order), taken(order.discount), Money.positive?(order.discount)},
      {gettext("Delivery"), delivery_price(order), order.delivery != nil},
      {tax(order), Amount.words(order.tax_total), Money.positive?(order.tax_total)},
      {gettext("Paid with store credit"), taken(order.credit), Money.positive?(order.credit)}
    ]
    |> Enum.filter(&elem(&1, 2))
  end

  defp taken(amount), do: amount |> Money.negate!() |> Amount.words()

  defp nothing_came?(money),
    do: Enum.all?([money.paid, money.held, money.refunded], &Money.zero?/1)

  defp delivery_price(%{delivery_price: price}) do
    if Money.zero?(price), do: gettext("Nothing, it is free"), else: Amount.words(price)
  end

  defp discount(%{discount_code: "" <> code}), do: gettext("Discount, {$code}", code: code)
  defp discount(_automatic), do: gettext("Discount")

  defp tax(%{tax_included: true}), do: gettext("Tax, in the prices")
  defp tax(_added), do: gettext("Tax")

  defp phone(order), do: Shapes.at(order.ship_to, :phone)

  defp to_do(%{state: :ended}), do: gettext("The order is canceled. Do not send it.")
  defp to_do(%{delivery: nil}), do: gettext("Nothing of it is sent.")

  defp to_do(%{payment_state: :refunded, stage: stage}) when stage in [:placed, :paid, :packed],
    do: gettext("All its money went back to the buyer, so nothing of it is to be sent.")

  defp to_do(%{state: :on_hold}),
    do: gettext("It is on hold. Release the hold before you pack it.")

  defp to_do(%{stage: :placed}),
    do: gettext("Do not pack it yet: it waits for its money.")

  defp to_do(%{stage: :paid, picked_up: true}),
    do: gettext("Get it ready, and press the button at the top. The buyer comes for it.")

  defp to_do(%{stage: :paid}),
    do: gettext("Print the packing slip, put it in the parcel, and press the button at the top.")

  defp to_do(%{stage: :packed, picked_up: true}),
    do: gettext("It is ready. Press the button at the top when the buyer has it.")

  defp to_do(%{stage: :packed}),
    do: gettext("It is packed. Press the button at the top when the courier has all of it.")

  defp to_do(%{stage: :shipped}),
    do: gettext("It is on its way. Press the button at the top when it has arrived.")

  defp to_do(%{payment_state: state}) when state in [:on_delivery, :part_paid],
    do: gettext("The buyer has it. Its money is still to come.")

  defp to_do(_over), do: gettext("The buyer has it. Nothing is left to do.")

  defp attempt(%{payments: []}), do: nil
  defp attempt(%{payments: payments}), do: Enum.max_by(payments, & &1.inserted_at, DateTime)

  defp paid_with(order, %{card_last4: "" <> last4}) when last4 != "",
    do: "#{Desk.way(order)} ···· #{last4}"

  defp paid_with(order, _no_card), do: Desk.way(order)

  defp pickup(order), do: Shapes.at(Shapes.at(order.delivery, :pickup), :name)

  defp risk(%{risk: nil}), do: Design.pill(:mute, gettext("No risk level"))
  defp risk(%{risk: :normal}), do: Design.pill(:ok, gettext("Low risk"))
  defp risk(%{risk: :elevated}), do: Design.pill(:warn, gettext("Look at it"))
  defp risk(%{risk: :highest}), do: Design.pill(:bad, gettext("High risk"))

  defp risk_words(%{risk_answered_at: %DateTime{} = at}),
    do: gettext("Somebody looked at it {$ago}: it is fine.", ago: Localized.ago(at))

  defp risk_words(%{risk: nil}), do: gettext("The provider says nothing about it.")
  defp risk_words(%{risk: :normal}), do: gettext("The provider sees nothing odd.")

  defp risk_words(_risky),
    do:
      gettext(
        "The provider finds it odd. Do the name, the email and the address belong together?"
      )

  defp busy_words(:link), do: gettext("Asking the payment provider for a link…")
  defp busy_words({:refund, _money, _by_hand?}), do: gettext("Giving the money back…")
  defp busy_words(_another), do: gettext("One moment…")

  defp tax_kept(order) do
    cond do
      Money.zero?(order.tax_total) and Shapes.at(order.tax, :left_out) == true ->
        gettext("Your team made this order without tax.")

      Money.zero?(order.tax_total) ->
        gettext("This order has no tax.")

      order.tax_included ->
        gettext("It is inside the prices.")

      true ->
        gettext("It was added to the prices.")
    end
  end
end
