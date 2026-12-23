# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Discounts.Index do
  @moduledoc """
  Every discount of a store, `/admin/dashboard/commerce/discounts`: the codes a buyer types and the offers a cart gets by
  itself, with what each one brought and what it cost.

  A master on All stores sees those of every store, with a store column and the money in US dollars, and picks the store as
  they make one. The list and the form are `MishkaCommerce.Offers.Fragments.DiscountList`.

  The kinds of `commerce:discount:kinds` are in the form, and are named in "Where a code can come from".

  `?segment=<id>`, from "Make a discount for them" on Segments, opens the form with that segment filled in.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.discounts")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.Buyers.Segments
  alias MishkaCommerce.{Failure, Offers, Settings}
  alias MishkaCommerce.Money, as: Amount
  alias MishkaCommerce.Offers.Changes.WhatChanged
  alias MishkaCommerce.Offers.{Discount, Figures, Guesses, Kinds}
  alias MishkaCommerceWeb.{Components, Design, UIAdapter}
  alias MishkaCommerceWeb.Parts.Offers.{Cards, List, Moves}
  alias MishkaCommerceWeb.Shared.{FormWindow, LiveSwitch, SavedViews, StoreName}
  alias MishkaGervaz.Table.Web.Live
  alias MishkaGervaz.Toast

  @list "commerce-discounts"
  @new "commerce-discount-new"
  @edit "commerce-discount-edit"
  @page_id "commerce-discounts-page"
  @moves ["pause", "resume", "start"]

  @impl true
  def mount(params, _session, %{assigns: %{current_user: user}} = socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Discounts"),
        store: StoreName.of(user.site_id),
        list: @list,
        new: @new,
        edit: @edit,
        page_id: @page_id,
        plugin_kinds: if(user.site_id, do: Kinds.infos(user.site_id), else: [])
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> SavedViews.attach(
        page: "discounts",
        all: gettext("Every discount"),
        never: ["q"],
        ready: [
          %{
            name: gettext("Codes that run now"),
            filters: %{"state" => "on", "how" => "code"},
            note: gettext("What a buyer can type at the checkout today.")
          },
          %{
            name: gettext("Automatic, running"),
            filters: %{"state" => "on", "how" => "automatic"},
            note: gettext("What a cart gets by itself today.")
          },
          %{
            name: gettext("With many single codes"),
            filters: %{"how" => "many"},
            note: gettext("Each of their codes works for one order.")
          }
        ]
      )
      |> LiveSwitch.tables(["discounts", "products", "store"], &numbers/1)
      |> numbers()
      |> for_segment(params)

    {:ok, new_socket}
  end

  defp for_segment(%{assigns: %{current_user: %{site_id: site_id}}} = socket, %{"segment" => id})
       when is_binary(site_id) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         true <- connected?(socket) and Segments.known?(id, site_id) do
      socket
      |> assign(:defaults, %{site_id: site_id, segment_id: id})
      |> FormWindow.show(@new)
    else
      _of_no_segment -> defaults(socket)
    end
  end

  defp for_segment(socket, _params), do: defaults(socket)

  defp defaults(%{assigns: %{current_user: %{site_id: site_id}}} = socket),
    do: assign(socket, :defaults, %{site_id: site_id})

  defp numbers(%{assigns: %{current_user: %{site_id: site_id} = user}} = socket) do
    assign(socket,
      numbers: Figures.numbers(user),
      guessed_at: Guesses.waiting(user),
      with_free_delivery: site_id && Settings.get(Offers.with_free_delivery_key(), site_id)
    )
  end

  @impl true
  def handle_event("free_delivery", _params, %{assigns: %{with_free_delivery: on?}} = socket)
      when is_boolean(on?) do
    %{current_user: user} = socket.assigns

    case Settings.put(user, Offers.with_free_delivery_key(), not on?, user.site_id) do
      {:ok, now?} ->
        new_socket =
          socket |> assign(:with_free_delivery, now?) |> Toast.push(:ok, delivery_words(now?))

        {:noreply, new_socket}

      {:error, error} ->
        Failure.log("the switch of codes with free delivery was not saved", :error, error, [])
        words = gettext("This could not be saved. Try again.")
        {:noreply, Toast.push(socket, :error, words)}
    end
  end

  def handle_event("free_delivery", _params, socket), do: {:noreply, socket}

  defp delivery_words(true), do: gettext("A cart with free delivery takes a code too now.")
  defp delivery_words(false), do: gettext("A cart with free delivery takes no code now.")

  ## What the list and the form tell the page

  @impl true
  def handle_info({:commerce, "discounts", _moment, _about} = message, socket),
    do: {:noreply, LiveSwitch.heard_line(socket, message, @list, &numbers/1)}

  def handle_info({:commerce, "products", _moment, %{id: id, site_id: site_id}}, socket) do
    new_socket =
      for discount <- Offers.naming(id, site_id), reduce: socket do
        socket ->
          news = {:commerce, "discounts", :changed, %{id: discount}}
          LiveSwitch.heard_line(socket, news, @list, &numbers/1)
      end

    {:noreply, new_socket}
  end

  def handle_info({:row_action, "copy_code", %{"id" => id}}, socket) do
    case Moves.find(id, socket.assigns.current_user) do
      %{code: code} when is_binary(code) ->
        words = gettext("{$code} is copied.", code: code)
        new_socket = socket |> Moves.copy(@page_id, code) |> Toast.push(:ok, words)
        {:noreply, new_socket}

      _gone_or_automatic ->
        {:noreply, Toast.push(socket, :error, gettext("This discount is gone."))}
    end
  end

  def handle_info({:row_action, event, %{"id" => id}}, socket) when event in @moves do
    case Moves.run(event, id, socket.assigns.current_user) do
      {:ok, _discount, words, opts} -> told(socket, id, :ok, words, opts)
      {:error, words} -> told(socket, id, :error, words)
    end
  end

  def handle_info({:form_saved, :create, %Discount{id: id}}, socket) do
    words = id |> Moves.find(socket.assigns.current_user) |> Moves.stands()
    link = [navigate: List.path(id), link_label: gettext("Open it")]
    new_socket = socket |> numbers() |> Toast.push(:ok, words, link)
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :update, %Discount{id: id} = saved}, socket) do
    now = Moves.find(id, socket.assigns.current_user)
    told(socket, id, :ok, Moves.stands(now), Moves.undo_of(id, WhatChanged.of(saved), :lost))
  end

  def handle_info({:toast_undo, {_what, id, _how} = undo}, socket) do
    case Moves.take_back(undo, socket.assigns.current_user) do
      :ok -> told(socket, id, :info, gettext("It is as it was before."))
      {:error, words} -> told(socket, id, :error, words)
    end
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  defp told(socket, id, tone, words, opts \\ []) do
    Live.touch(@list, [id])
    new_socket = socket |> numbers() |> Toast.push(tone, words, opts)
    {:noreply, new_socket}
  end

  ## The words of the page

  defp of_stores(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{Your {$count} store, money in USD.}}
      *   {{All {$count} stores, money in USD.}}\
      """,
      count: count
    )
  end

  defp runs_now(%{states: %{on: count}}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      0   {{No discount works at the checkout right now.}}
      one {{{$count} discount works at the checkout right now.}}
      *   {{{$count} discounts work at the checkout right now.}}\
      """,
      count: count
    )
  end

  defp tiles(%{states: states} = numbers) do
    [
      %{
        label: gettext("Work right now"),
        value: Localized.number(states.on),
        note: waiting(states),
        icon: "tag",
        tone: :ok,
        testid: "commerce-discounts-tile-on"
      },
      %{
        label: gettext("Orders with a discount"),
        value: Localized.number(numbers.orders),
        note: gettext("in 30 days"),
        icon: "receipt",
        tone: :info,
        testid: "commerce-discounts-tile-orders"
      },
      %{
        label: gettext("Sales with a discount"),
        value: Amount.format(numbers.sales),
        note: gettext("in 30 days"),
        icon: "trend",
        tone: :blue,
        testid: "commerce-discounts-tile-sales"
      },
      %{
        label: gettext("Given away"),
        value: Amount.format(numbers.given),
        note: List.back(numbers.sales.minor, numbers.given.minor) || gettext("in 30 days"),
        icon: "gift",
        tone: :warn,
        testid: "commerce-discounts-tile-given"
      }
    ]
  end

  defp waiting(%{off: 0, scheduled: 0}), do: gettext("none paused or scheduled")

  defp waiting(%{off: paused, scheduled: scheduled}) do
    gettext("{$paused} paused, {$scheduled} scheduled",
      paused: Localized.number(paused),
      scheduled: Localized.number(scheduled)
    )
  end

  defp back_entry(%{sales: %{minor: sales}, given: %{minor: given}}) when given > 0 do
    words =
      gettext("For each 1 given away, {$times} came in as sales", times: List.times(sales, given))

    Design.pill(:ok, words)
  end

  defp back_entry(_nothing), do: nil

  defp meets do
    [
      {"card", gettext("One code for each order"),
       gettext("The buyer picks which one. A second code takes the place of the first.")},
      {"bolt", gettext("An automatic discount and a code"),
       gettext("Both count when each allows the other, the automatic one first.")},
      {"swap", gettext("Two automatic discounts"),
       gettext("The buyer gets the one that saves more.")},
      {"shield", gettext("Never below zero"),
       gettext("A discount stops at the price of the items.")},
      {"percent", gettext("Tax"), gettext("It is counted after the discount.")}
    ]
  end

  defp together(%{together: together}) do
    gettext(
      "Used together with: nothing else {$none}, delivery discounts {$delivery}, any other discount {$any}.",
      none: Localized.number(together.none),
      delivery: Localized.number(together.delivery),
      any: Localized.number(together.any)
    )
  end

  defp from_where do
    [
      {"mail", gettext("Emails and the newsletter"),
       gettext("Write the code in a letter, or hand out its link.")},
      {"user", gettext("A group of buyers"),
       gettext("A discount can be only for a segment, such as buyers with a tag.")},
      {"grid", gettext("Many single codes"),
       gettext("Make up to 5,000 at once, each for one order, and export them as a file.")}
    ]
  end
end
