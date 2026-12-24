# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Return.Index do
  @moduledoc """
  One return, `/admin/dashboard/commerce/returns/:id` (#47): what comes back and why, how far it is, what the buyer gets for it, and the one next thing
  to do: say yes, say it came back, give the money.

  Everything on it is read and written in the store of the return, for a master on All stores too. A return of another store and one that never was
  are the same "not here". What the page offers is `MishkaCommerceWeb.Parts.Returns.ReturnDesk`, and what a press does
  `MishkaCommerceWeb.Parts.Returns.ReturnMoves`.

  Saying yes, that it came back, and sending another one have an Undo. Money and store credit are asked about once with their amount, for they
  cannot be taken back. Giving money asks the provider, so it runs beside the page with its buttons still until it answers.

  ## Places

    * `commerce:return:actions` - a button of the header
    * `commerce:return:money` - under the money, such as a restocking fee that is told
    * `commerce:return:side` - a card of the narrow column

  Each part is given the return as its record.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.return")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, RecordPage, Windows}
  alias MishkaCommerce.{Amount, Events, Failure}
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerce.Returns.WayForm
  alias MishkaCommerceWeb.{Components, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Orders.OrderWords
  alias MishkaCommerceWeb.Parts.Returns.{ReturnDesk, ReturnFields, ReturnMoves, ReturnWords}
  alias MishkaCommerceWeb.Shared.{DoneBy, FormWindow, LiveSwitch, StoreName}
  alias MishkaGervaz.Messages
  alias MishkaGervaz.Toast

  @way "commerce-return-way"
  @presses %{"approve" => :approve}
  @received %{"restock" => true, "write_off" => false}

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    new_socket =
      socket
      |> assign(page_title: gettext("Return"), return: nil, busy: false, way_form: @way)
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> LiveSwitch.tables(["returns", "orders"], &heard/1)
      |> found(id)

    {:ok, new_socket}
  end

  defp found(%{assigns: %{current_user: current}} = socket, id) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         {:ok, %{site_id: site_id} = return} <- ReturnMoves.read(id, current) do
      user = if current.site_id, do: current, else: AdminSite.acting(current, site_id)

      assign(socket,
        return: return,
        user: user,
        desk: ReturnDesk.of(return, user),
        way: ReturnFields.way(return),
        store: socket.assigns.all_sites && StoreName.of(site_id)
      )
    else
      _not_here -> assign(socket, :return, nil)
    end
  end

  defp heard(%{assigns: %{return: nil}} = socket), do: socket
  defp heard(socket), do: again(socket)

  defp again(%{assigns: %{return: %{id: id}}} = socket), do: found(socket, id)

  ## The buttons

  @impl true
  def handle_event(_event, _params, %{assigns: %{return: nil}} = socket), do: {:noreply, socket}

  def handle_event(event, _params, socket) when is_map_key(@presses, event),
    do: {:noreply, press(socket, @presses[event], %{})}

  def handle_event(event, _params, socket) when is_map_key(@received, event),
    do: {:noreply, press(socket, :receive, %{restock: @received[event]})}

  def handle_event("ask_decline", _params, socket) do
    confirm = [
      title: gettext("Decline this return?"),
      body: gettext("The buyer gets your reason by email. This cannot be taken back."),
      tone: :danger,
      confirm_label: gettext("Decline"),
      reason: [
        label: gettext("Why, for the buyer"),
        placeholder: gettext("Such as: it was used, and the seal is broken"),
        required: true
      ]
    ]

    {:noreply, Ask.ask(socket, confirm, nil, "decline", %{})}
  end

  def handle_event("decline", %{"reason" => "" <> why}, socket),
    do: {:noreply, press(socket, :decline, %{why: why})}

  def handle_event("wants", %{"option" => wants}, socket),
    do: {:noreply, press(socket, :choose, %{wants: wants})}

  def handle_event("way", %{"option" => way}, socket),
    do: {:noreply, press(socket, :choose, %{way_back: way})}

  def handle_event("ask_settle", _params, %{assigns: %{return: return, desk: desk}} = socket),
    do: {:noreply, Ask.ask(socket, question(return, desk), nil, &settled(&1, return, desk.due))}

  def handle_event("take_back_another", _params, socket),
    do: {:noreply, press(socket, :take_back_another, %{})}

  def handle_event("commerce_part", %{"key" => key} = params, socket),
    do: {:noreply, Slots.handle(Events.return_actions(), key, socket, params)}

  def handle_event(_another, _params, socket), do: {:noreply, again(socket)}

  defp press(%{assigns: %{return: return}} = socket, action, facts),
    do: socket |> ReturnMoves.press(action, return, facts) |> again()

  defp question(%{wants: :another, lines: lines}, _desk) do
    [
      title: gettext("Send another one?"),
      body:
        gettext(
          "A new order with {$items} is made for the same buyer and the same address. It costs them nothing, and it waits to be packed.",
          items: OrderWords.items(Enum.sum_by(lines, & &1.quantity))
        ),
      tone: :info,
      confirm_label: gettext("Make the order")
    ]
  end

  defp question(%{wants: :credit}, %{due: due}) do
    [
      title: gettext("Give {$amount} of store credit?", amount: Amount.words(due)),
      body: gettext("The buyer pays with it at a next order. This cannot be taken back."),
      tone: :warn,
      confirm_label: gettext("Give the credit")
    ]
  end

  defp question(%{wants: :money}, %{due: due, by_hand: by_hand?}) do
    hand = by_hand? && gettext("It was paid by hand, so hand the money to the buyer yourself.")

    [
      title: gettext("Give {$amount} back?", amount: Amount.words(due)),
      body:
        [hand, gettext("It goes back the way it was paid. This cannot be taken back.")]
        |> Enum.filter(& &1)
        |> Enum.join(" "),
      tone: :warn,
      confirm_label: gettext("Give {$amount} back", amount: Amount.words(due))
    ]
  end

  # What was asked about is what is given: somebody may have changed it while the question was open.
  defp settled(%{assigns: %{busy: false} = assigns} = socket, asked, due) do
    %{return: now, desk: desk, user: user} = assigns

    if now.wants == asked.wants and Amount.same?(desk.due, due) do
      socket
      |> assign(:busy, true)
      |> Messages.start_async(:settled, fn -> ReturnMoves.act(:settle, now, %{}, user) end)
    else
      words = gettext("Somebody changed this return at the same moment. Look at it again.")
      tells(socket, :warn, words, ms: 9_000)
    end
  end

  defp settled(socket, _asked, _due),
    do: Toast.push(socket, :info, gettext("One moment, the last press is still running."))

  @impl true
  def handle_async(:settled, {:ok, answer}, socket) do
    new_socket = socket |> assign(:busy, false) |> again()

    case answer do
      {:ok, return} -> {:noreply, ReturnMoves.told(new_socket, :settle, return)}
      {:error, sentence} -> {:noreply, Toast.push(new_socket, :error, sentence, ms: 12_000)}
    end
  end

  def handle_async(:settled, {:exit, reason}, socket) do
    Failure.log("the money of a return did not end", :exit, reason, [])

    words = gettext("Something went wrong. Look at the money before you try again.")
    new_socket = socket |> assign(:busy, false) |> tells(:error, words)
    {:noreply, new_socket}
  end

  @impl true
  def handle_info({:commerce, _area, _moment, _about}, %{assigns: %{return: nil}} = socket),
    do: {:noreply, socket}

  def handle_info({:commerce, _area, _moment, %{id: id}} = message, socket) do
    %{return: return} = socket.assigns

    if id in [return.id, return.order_id, return.replacement_id],
      do: {:noreply, LivePage.heard_row(socket, message, %{}, &heard/1)},
      else: {:noreply, socket}
  end

  def handle_info({:form_saved, :create, %WayForm{}}, socket),
    do: {:noreply, tells(socket, :ok, gettext("Saved."))}

  def handle_info({:toast_undo, {:return_undo, action, id}}, socket) do
    new_socket = ReturnMoves.undone(socket, action, id)
    {:noreply, again(new_socket)}
  end

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp tells(socket, tone, words, opts \\ []),
    do: socket |> again() |> Toast.push(tone, words, opts)

  ## The words of the page

  defp sub(%{about_order: about} = return) do
    Bidi.dotted([
      ReturnWords.buyer(about),
      ReturnWords.translated(return.reason_label),
      gettext("asked {$ago}", ago: Localized.ago(return.asked_at)),
      if(return.asked_by == :person, do: gettext("written down by your team"))
    ])
  end

  defp options(choices), do: for({label, value} <- choices, do: %{label: label, value: value})

  defp any?(%Money{} = amount), do: Money.positive?(amount)
  defp any?(_none), do: false

  defp chosen(%{asked_wants: wants, asked_way: way}),
    do: Bidi.dotted([ReturnWords.wants(wants), ReturnWords.way(way)])

  defp note(:credit), do: gettext("store credit")
  defp note(:money), do: gettext("money")
end
