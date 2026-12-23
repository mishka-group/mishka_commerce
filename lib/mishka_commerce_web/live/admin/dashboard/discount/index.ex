# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Discount.Index do
  @moduledoc """
  One discount, `/admin/dashboard/commerce/discounts/:id`: what it brought, a try of it on three carts as the checkout
  counts, its use day by day, its rules, its codes, and what was done to it.

  Everything is read and written in the discount's own store, for a master on All stores too. One of another store, one
  that is deleted and one that never was are the same "not here".

  ## Places

    * `commerce:discount:actions` - a button of the header
    * `commerce:discount:side` - a card of the narrow column

  Each part is given the discount as its record. The orders that used it join the wide column with the orders.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.discount")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, RecordPage, Windows}
  alias MishkaCommerce.{Catalogue, Events, Failure, Offers}
  alias MishkaCommerce.Catalogue.Collections
  alias MishkaCommerce.Offers.Changes.WhatChanged
  alias MishkaCommerce.Offers.{CodeFile, CodesForm, Discount, Examples, Figures, History, Kinds}
  alias MishkaCommerceWeb.{Components, SidebarMenu, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Offers.{Cards, List, Moves, Words}
  alias MishkaCommerceWeb.Shared.{FormWindow, LiveSwitch, Refusal, StoreName}
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.JS

  @edit "commerce-discount-edit"
  @many "commerce-discount-many"
  @moves ["pause", "resume", "start", "duplicate"]
  @tries ["small", "usual", "big"]

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Discount"),
        id: id,
        discount: nil,
        examples: nil,
        try: "usual",
        edit: @edit,
        many: @many
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> LiveSwitch.tables(["discounts", "segments", "products"], &found/1)
      |> found()

    {:ok, new_socket}
  end

  defp found(%{assigns: %{id: id, current_user: user}} = socket) do
    case Moves.find(id, user) do
      nil -> assign(socket, :discount, nil)
      discount -> about(socket, discount, user)
    end
  end

  defp about(socket, %{site_id: site_id} = discount, user) do
    opts = Moves.as(user, discount)

    socket
    |> assign(
      id: discount.id,
      discount: discount,
      user: opts[:actor],
      store: socket.assigns.all_sites && StoreName.of(site_id),
      days: Figures.by_day(discount, actor: opts[:actor]),
      history: History.of(discount),
      codes: codes(discount, opts),
      examples: socket.assigns.examples || Examples.carts(site_id, discount.currency),
      link: shop_link(discount),
      only: limited(discount),
      sees_buyers?: sees_buyers?(opts[:actor])
    )
    |> tried()
  end

  defp codes(%{batch: nil}, _opts), do: []
  defp codes(%{id: id}, opts), do: MishkaCommerce.discount_codes!(id, opts ++ [query: [limit: 3]])

  defp shop_link(%{code: code, site_id: site_id}) when is_binary(code) do
    case SiteState.get(site_id) do
      {:ok, %{host: host}} -> "https://#{host}/?" <> URI.encode_query(code: code)
      {:error, :not_found} -> nil
    end
  end

  defp shop_link(_automatic), do: nil

  defp sees_buyers?(user) do
    AccessPermissions.match?(user, %{}, permissions: SidebarMenu.permissions("commerce.segments"))
  end

  defp tried(%{assigns: %{discount: nil}} = socket), do: socket

  defp tried(%{assigns: %{discount: discount, examples: examples, try: try}} = socket) do
    example = Enum.find(examples, &(to_string(&1.key) == try))

    assign(socket,
      example: example,
      applied: Offers.try_out(example.cart, discount, discount.code)
    )
  end

  ## The buttons

  @impl true
  def handle_event("try", %{"option" => try}, %{assigns: %{discount: %{}}} = socket)
      when try in @tries,
      do: {:noreply, tried(assign(socket, :try, try))}

  def handle_event(event, _params, %{assigns: %{discount: %{id: id}}} = socket)
      when event in @moves,
      do: {:noreply, moved(socket, event, id)}

  def handle_event("copied", %{"what" => "link"}, socket),
    do: {:noreply, Toast.push(socket, :ok, gettext("The link is copied."))}

  def handle_event("copied", _params, %{assigns: %{discount: %{code: code}}} = socket)
      when is_binary(code),
      do: {:noreply, Toast.push(socket, :ok, gettext("{$code} is copied.", code: code))}

  def handle_event("ask_remove", _params, %{assigns: %{discount: %{state: :on}}} = socket) do
    words =
      gettext(
        "Pause it first. A discount that works at the checkout cannot be deleted in one press."
      )

    {:noreply, Toast.push(socket, :warn, words)}
  end

  def handle_event("ask_remove", _params, %{assigns: %{discount: %{id: id} = discount}} = socket) do
    confirm = [
      title: gettext("Delete {$name}?", name: discount.name),
      body:
        gettext(
          "Orders that used it keep their price and still name it. Its codes stop working and are free to use again."
        ),
      tone: :danger,
      confirm_label: gettext("Delete it")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, &moved(&1, "remove", id))}
  end

  def handle_event("ask_drop", _params, %{assigns: %{discount: %{} = discount}} = socket) do
    confirm = [
      title: drop_title(discount.batch_count),
      body:
        gettext(
          "The codes stop working at once. Orders that used one keep their price, and the main code stays."
        ),
      tone: :danger,
      confirm_label: gettext("Delete the codes")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, &dropped(&1, discount))}
  end

  def handle_event(
        "commerce_part",
        %{"key" => key} = params,
        %{assigns: %{discount: %{}}} = socket
      ),
      do: {:noreply, Slots.handle(Events.discount_actions(), key, socket, params)}

  # A button of a page whose discount went away meanwhile.
  def handle_event(_event, _params, socket), do: {:noreply, found(socket)}

  defp moved(socket, event, id) do
    case Moves.run(event, id, socket.assigns.current_user) do
      {:ok, _discount, words, opts} -> told(socket, :ok, words, opts)
      {:error, words} -> told(socket, :error, words)
    end
  end

  defp dropped(socket, discount) do
    case MishkaCommerce.drop_discount_codes(discount, Moves.as(socket.assigns.user, discount)) do
      {:ok, _discount} ->
        told(socket, :ok, gettext("The single codes are deleted."))

      {:error, error} ->
        Failure.log("the single codes of a discount were not deleted", :error, error, [])
        told(socket, :error, Refusal.sentence(error))
    end
  end

  defp told(socket, tone, words, opts \\ []),
    do: socket |> found() |> Toast.push(tone, words, opts)

  defp drop_title(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{Delete the {$count} single code?}}
      *   {{Delete the {$count} single codes?}}\
      """,
      count: count
    )
  end

  ## What the forms tell the page

  # Another automatic discount changes what the carts come to and nothing else here, so a busy shop's uses of the others
  # cost this page no count.
  @impl true
  def handle_info({:commerce, area, _moment, %{id: id}} = message, socket)
      when area in ["discounts", "segments"] do
    read = if about_this?(area, id, socket.assigns), do: &found/1, else: &tried/1
    {:noreply, LivePage.heard_row(socket, message, %{}, read)}
  end

  def handle_info({:commerce, "products", _moment, %{id: id}} = message, socket) do
    if about_this?("products", id, socket.assigns),
      do: {:noreply, LivePage.heard_row(socket, message, %{}, &found/1)},
      else: {:noreply, socket}
  end

  def handle_info(
        {:form_saved, :update, %Discount{id: id} = saved},
        %{assigns: %{id: id}} = socket
      ) do
    before = socket.assigns.discount
    socket = found(socket)
    words = saved(before, socket.assigns.discount)
    {:noreply, Toast.push(socket, :ok, words, Moves.undo_of(id, WhatChanged.of(saved), before))}
  end

  def handle_info({:form_saved, :create, %CodesForm{count: count}}, socket),
    do: {:noreply, codes_made(found(socket), count)}

  def handle_info({:toast_undo, {_what, _id, _how} = undo}, socket) do
    case Moves.take_back(undo, socket.assigns.current_user) do
      :ok -> {:noreply, told(socket, :info, gettext("It is as it was before."))}
      {:error, words} -> {:noreply, told(socket, :error, words)}
    end
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  defp codes_made(%{assigns: %{discount: %{codes_waiting: waiting}}} = socket, count)
       when waiting > 0 do
    words =
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} code is being made. The bell tells you when the file is ready.}}\n* {{{$count} codes are being made. The bell tells you when the file is ready.}}",
        count: count
      )

    Toast.push(socket, :info, words)
  end

  defp codes_made(socket, count), do: Toast.push(socket, :ok, made(count))

  defp about_this?("discounts", id, %{id: id}), do: true
  defp about_this?("segments", id, %{discount: %{segment_id: id}}), do: true

  defp about_this?("products", id, %{discount: %{} = discount}),
    do: id in discount.product_ids or id in discount.collection_ids

  defp about_this?(_area, _another, _assigns), do: false

  defp saved(%{state: same}, %{state: same}),
    do: gettext("Saved. The next cart gets the new rules.")

  defp saved(_before, %{state: :scheduled, starts_on: day}),
    do: gettext("Saved. It waits until {$day}.", day: Localized.date(day))

  defp saved(_before, %{state: :ended}),
    do: gettext("Saved. Its end has passed, so it has ended.")

  defp saved(_before, %{state: :idle} = discount),
    do: gettext("Saved.") <> " " <> Moves.stands(discount)

  defp saved(_before, %{state: :on}), do: gettext("Saved. It works at the checkout now.")
  defp saved(_before, _discount), do: gettext("Saved. The next cart gets the new rules.")

  defp made(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} code is made. It works for one order. The file is ready to export.}}
      *   {{{$count} codes are made. Each works for one order. The file is ready to export.}}\
      """,
      count: count
    )
  end

  ## The words of the page

  defp under(discount) do
    [Kinds.gives(discount), Words.rules(discount), Words.runs(discount)]
    |> Enum.reject(&(&1 == ""))
    |> Enum.join(" · ")
  end

  defp tiles(%{month_sales: sales, month_given: given, month_uses: uses} = discount) do
    [
      %{
        label: gettext("Used"),
        value: List.used_words(discount.uses_count, discount.limit_total),
        note: gettext("{$count} in 30 days", count: uses || 0),
        icon: "receipt",
        tone: :info,
        testid: "commerce-discount-tile-used"
      },
      %{
        label: gettext("Sales with it"),
        value: Words.money(sales || 0, discount.currency),
        note: gettext("in 30 days"),
        icon: "trend",
        tone: :blue,
        testid: "commerce-discount-tile-sales"
      },
      %{
        label: gettext("Given away"),
        value: Words.money(given || 0, discount.currency),
        note: List.back(sales, given) || gettext("in 30 days"),
        icon: "gift",
        tone: :warn,
        testid: "commerce-discount-tile-given"
      },
      %{
        label: gettext("Average order with it"),
        value: average(sales, uses, discount.currency),
        note: gettext("in 30 days"),
        icon: "cart",
        tone: :ok,
        testid: "commerce-discount-tile-average"
      }
    ]
  end

  defp average(sales, uses, currency) when is_integer(sales) and is_integer(uses) and uses > 0,
    do: Words.money(div(sales, uses), currency)

  defp average(_sales, _uses, _currency), do: "–"

  defp tries do
    [
      %{value: "small", label: gettext("Small cart")},
      %{value: "usual", label: gettext("Usual cart")},
      %{value: "big", label: gettext("Big cart")}
    ]
  end

  defp thing(%{name: nil}), do: gettext("An example thing")
  defp thing(%{name: name}), do: name

  defp tried_as(%{segment_id: id}) when is_binary(id),
    do: gettext("Tried as a new buyer who is in its segment.")

  defp tried_as(_discount), do: gettext("Tried as a new buyer with a first order.")

  defp how(%{automatic: true}), do: gettext("By itself, every cart that fits")
  defp how(_by_code), do: gettext("A code the buyer types")

  defp from(%{cart_from_minor: 0}), do: gettext("Any cart")
  defp from(%{cart_from_minor: minor, currency: currency}), do: Words.money(minor, currency)

  defp who(%{first_order_only: true} = discount),
    do: gettext("{$who}, on a first order", who: buyers(discount))

  defp who(discount), do: buyers(discount)

  defp buyers(%{segment_name: name}) when is_binary(name), do: name
  defp buyers(%{segment_id: nil}), do: gettext("Every buyer")
  defp buyers(_its_segment_is_gone), do: gettext("Nobody")

  defp often(%{once_per_customer: true}), do: gettext("Once for each buyer")
  defp often(_discount), do: gettext("As often as they like")

  defp together(%{together: :none}), do: gettext("Nothing else")
  defp together(%{together: :delivery}), do: gettext("Delivery discounts")
  defp together(%{together: :any}), do: gettext("Any other discount")

  defp limited(%{product_ids: [], collection_ids: []}), do: nil

  defp limited(%{product_ids: products, collection_ids: collections, site_id: site_id}) do
    named = for {name, id} <- Collections.names(site_id), id in collections, do: name

    case named ++ Catalogue.names(products, site_id) do
      [] -> gettext("Nothing: it is deleted")
      names -> gettext("Only {$names}", names: Localized.list(names))
    end
  end

  defp entries(history) do
    Enum.map(history, fn %{action: action, at: at, who: who} ->
      {title, icon, tone} = happened(action)
      %{title: title, icon: icon, tone: tone, note: who, at: Localized.date(at)}
    end)
  end

  defp happened(action) when action in [:create, :master_create],
    do: {gettext("Created"), "plus", :info}

  defp happened(:duplicate), do: {gettext("Copied from another discount"), "copy", :info}
  defp happened(:pause), do: {gettext("Paused"), "pause", :warn}
  defp happened(:resume), do: {gettext("Runs again"), "play", :ok}
  defp happened(:start_now), do: {gettext("Started by hand"), "play", :ok}
  defp happened(:put_back), do: {gettext("The start was taken back"), "undo", :mute}
  defp happened(:make_codes), do: {gettext("Single codes made"), "grid", :info}
  defp happened(:drop_codes), do: {gettext("Single codes deleted"), "trash", :bad}
  defp happened(:remove), do: {gettext("Deleted"), "trash", :bad}
  defp happened(:restore), do: {gettext("Brought back"), "undo", :ok}
  defp happened(_update), do: {gettext("Rules changed"), "edit", :mute}

  defp more_codes(%{batch_count: count}, shown),
    do: gettext("and {$count} more", count: count - length(shown))

  defp still_made(%{codes_waiting: waiting}),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} more is being made.}}\n* {{{$count} more are being made.}}",
        count: waiting
      )

  defp copy(text, what) do
    "mishka:copy"
    |> JS.dispatch(detail: %{text: text})
    |> JS.push("copied", value: %{what: what})
  end
end
