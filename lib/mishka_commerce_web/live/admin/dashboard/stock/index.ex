# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Stock.Index do
  @moduledoc """
  What a store has on the shelf, variant by variant, `/admin/dashboard/commerce/stock` (#34): the batches on their way,
  the list and its count, the log, the rules and the places.

  Whoever keeps the stock changes it here; whoever keeps the catalogue alone sees the same page without its buttons.
  A master on All stores sees every store's, and picks the store as they add a batch or a place. What is pressed is read
  again as the person, so an id that was sent by hand is one they may change. The tab, the search, the order and the view
  are in the address. A batch that is received or does not come takes its card away with the button that was pressed, so
  the keyboard goes to "Expect a batch" beside it.

  "Count the shelf" is a table of its own in the place of the list (`counting`), over every variant, 40 at a time. A person
  counts the shelf they stand before, so in a store of several places it asks which one, and a place that is open offers it
  too. On All stores it counts the Shop of each. The place is fixed for that table: another one is counted after this one is
  saved or left, and what was typed for one is never saved for another.

  ## Places

    * `commerce:stock:filters` - a filter of the list, such as a supplier
    * `commerce:stock:locations` - under the places, such as a warehouse with bins
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.stock")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, Windows}
  alias MishkaCommerce.{Amount, Events, Failure, Stock}
  alias MishkaCommerce.Helpers.{Bidi, Reader}

  alias MishkaCommerce.Stock.{
    Batch,
    Figures,
    Location,
    LowFromForm,
    MoveForm,
    Sheet,
    Shelf,
    StockMove
  }

  alias MishkaCommerceWeb.{Components, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Stock.{Drawer, List, Rules, Words}
  alias MishkaCommerceWeb.Shared.{FormWindow, IoPage, LiveSwitch, Refusal, SavedViews, StoreName}
  alias MishkaCommerceWeb.Templates.EditGrid
  alias MishkaCommerceWeb.Templates.EditGrid.Leaving
  alias MishkaGervaz.Table.Web.{Live, UrlSync}
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.JS

  @list "commerce-stock"
  @count_rows 40
  @batches "commerce-batches"
  @places "commerce-places"
  @undo_ms 20_000
  @windows %{
    change: "commerce-stock-change",
    low: "commerce-stock-low-from",
    batch: "commerce-stock-batch",
    move: "commerce-stock-move",
    place: "commerce-stock-place-form",
    which: "commerce-stock-which",
    variant_drawer: "commerce-stock-variant",
    place_drawer: "commerce-stock-place"
  }

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Stock"),
        store: StoreName.of(user.site_id),
        keeper?: List.keeper?(user),
        windows: @windows,
        list: @list,
        batches: @batches,
        places: @places,
        url_state: nil,
        way: "all",
        rules: Rules.read(user),
        variant: nil,
        place: nil,
        counting: nil,
        count_rows: %{page_size: @count_rows},
        low: nil,
        changing: %{},
        moving: %{site_id: user.site_id}
      )
      |> Ask.attach()
      |> Leaving.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> IoPage.attach("stock")
      |> Toast.attach()
      |> SavedViews.attach(page: "stock", all: gettext("Every variant"), ready: [])
      |> LiveSwitch.tables("stock", &all_again/1)
      |> figures()

    {:ok, new_socket}
  end

  @impl true
  def handle_params(params, uri, socket),
    do: {:noreply, assign(socket, :url_state, UrlSync.decode(params, uri, Shelf))}

  defp ready(figures) do
    [
      %{
        count: figures.reorder,
        name: gettext("Low or sold out, nothing on its way"),
        filters: %{"mark" => "reorder", "order" => "soonest"},
        note: gettext("Variants of live products that run out and have no batch expected.")
      },
      %{
        count: figures.waiting,
        name: gettext("Buyers wait for it"),
        filters: %{"mark" => "waiting"},
        note: gettext("Sold out variants that buyers left their email for.")
      },
      %{
        count: figures.holding,
        name: gettext("Held by orders, runs out soonest"),
        filters: %{"tab" => "held", "order" => "soonest"},
        note: gettext("What open orders hold, with the shortest cover first.")
      }
    ]
  end

  defp figures(%{assigns: %{current_user: user}} = socket) do
    figures = Figures.of(user)

    socket
    |> assign(figures: figures, own_places: own_places(user))
    |> SavedViews.ready(ready(figures))
  end

  defp own_places(%{site_id: nil}), do: []

  defp own_places(%{site_id: site_id} = user),
    do: MishkaCommerce.list_places!(Reader.acting(user, site_id))

  defp log(way), do: "commerce-stock-moves-" <> way

  defp count(place), do: "commerce-stock-count-" <> place

  defp rows(%{counting: nil}), do: @list
  defp rows(%{counting: place}), do: count(place)

  defp all_again(%{assigns: %{variant: variant, place: place, current_user: user}} = socket) do
    for id <- [rows(socket.assigns), @batches, log(socket.assigns.way), @places],
        do: send_update(Live, id: id, gervaz_refresh: true)

    socket
    |> assign(
      variant: variant && Drawer.variant(variant.shelf.id, user),
      place: place && Drawer.place(place.place.id, user)
    )
    |> figures()
  end

  ## What is pressed

  @impl true
  def handle_event("stock_open", %{"id" => id}, socket) do
    case Drawer.variant(id, socket.assigns.current_user) do
      nil ->
        {:noreply, gone(socket)}

      variant ->
        new_socket =
          socket |> assign(:variant, variant) |> Windows.open(@windows.variant_drawer, :drawer)

        {:noreply, new_socket}
    end
  end

  def handle_event("stock_place", %{"id" => id}, socket) do
    case Drawer.place(id, socket.assigns.current_user) do
      nil ->
        {:noreply, gone(socket)}

      place ->
        new_socket =
          socket |> assign(:place, place) |> Windows.open(@windows.place_drawer, :drawer)

        {:noreply, new_socket}
    end
  end

  def handle_event("stock_low", %{"id" => id}, %{assigns: %{keeper?: true}} = socket) do
    case Drawer.variant(id, socket.assigns.current_user) do
      nil ->
        {:noreply, gone(socket)}

      %{shelf: shelf} = variant ->
        low = %{
          name: Drawer.low_name(variant, socket.assigns.current_user),
          given: %{variant_id: id, low_from: shelf.low_from}
        }

        new_socket = socket |> assign(:low, low) |> FormWindow.show(@windows.low)
        {:noreply, new_socket}
    end
  end

  def handle_event("stock_change", %{"id" => id}, %{assigns: %{keeper?: true}} = socket),
    do: {:noreply, change(socket, id)}

  def handle_event("stock_move", params, %{assigns: %{keeper?: true}} = socket) do
    %{current_user: user} = socket.assigns

    given =
      case params["from"] && Drawer.place(params["from"], user) do
        %{place: %{id: id, site_id: site_id}} -> %{site_id: site_id, from_id: id}
        _anywhere -> %{site_id: user.site_id}
      end

    new_socket = socket |> assign(:moving, given) |> FormWindow.show(@windows.move)
    {:noreply, new_socket}
  end

  def handle_event("stock_count", params, %{assigns: %{keeper?: true, counting: nil}} = socket),
    do: {:noreply, count_at(socket, params["place"], socket.assigns.own_places)}

  def handle_event("stock_count_over", _params, socket),
    do: {:noreply, assign(socket, :counting, nil)}

  def handle_event("stock_log", %{"option" => way}, socket) when way in ["all", "hand", "orders"],
    do: {:noreply, assign(socket, :way, way)}

  def handle_event("stock_rule", %{"rule" => rule}, %{assigns: %{current_user: user}} = socket) do
    case Rules.turn(user, rule) do
      {:ok, words} ->
        new_socket = socket |> assign(:rules, Rules.read(user)) |> Toast.push(:info, words)
        {:noreply, new_socket}

      :error ->
        {:noreply, Toast.push(socket, :error, gettext("This could not be saved. Try again."))}
    end
  end

  def handle_event("place_remove", %{"id" => id}, %{assigns: %{keeper?: true}} = socket) do
    new_socket =
      case Drawer.place(id, socket.assigns.current_user) do
        nil -> gone(socket)
        %{place: place} -> remove_place(socket, place)
      end

    {:noreply, new_socket}
  end

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  defp remove_place(%{assigns: %{current_user: user}} = socket, place) do
    case MishkaCommerce.remove_place(place, Reader.acting(user, place.site_id)) do
      {:ok, _removed} ->
        words = gettext("{$place} is no longer a place of the store.", place: place.name)

        socket
        |> Windows.close(@windows.place_drawer)
        |> assign(:place, nil)
        |> offer_undo(:info, words, {:place_back, place})

      {:error, error} ->
        Toast.push(socket, :warn, Refusal.sentence(error))
    end
  end

  defp count_at(socket, nil, [_shop, _another | _more]), do: Windows.open(socket, @windows.which)
  defp count_at(socket, nil, _one_place), do: counting(socket, "shops")

  defp count_at(%{assigns: %{current_user: user}} = socket, id, _places) do
    case Sheet.place(id, user) do
      nil -> gone(socket)
      %{place: %{id: id}} -> counting(socket, id)
    end
  end

  defp counting(socket, place) do
    words =
      gettext("Type what is on the shelf to sell. Only the rows you change are saved.")

    socket
    |> Windows.close(@windows.which)
    |> Windows.close(@windows.place_drawer)
    |> assign(:counting, place)
    |> focus_on(count(place) <> "-part")
    |> Toast.push(:info, words)
  end

  defp gone(socket), do: Toast.push(socket, :info, gettext("It is not here any more."))

  defp offer_undo(socket, tone, words, undo),
    do: did(socket, tone, words, undo: undo, ms: @undo_ms)

  defp did(socket, tone, words, opts \\ []),
    do: socket |> all_again() |> Toast.push(tone, words, opts)

  ## What the lists and the forms tell the page

  @impl true
  def handle_info({:commerce, "stock", _moment, _about} = message, socket) do
    case LivePage.held(socket) do
      nil -> {:noreply, LivePage.soon(socket, &all_again/1)}
      _waiting -> {:noreply, LivePage.heard_row(socket, message, %{}, &all_again/1)}
    end
  end

  def handle_info({:row_action, "stock_change", %{"id" => id}}, socket),
    do: {:noreply, change(socket, id)}

  def handle_info({:row_action, "batch_receive", %{"id" => id}}, socket),
    do: {:noreply, batch(socket, id, &MishkaCommerce.receive_batch/2, &received/2)}

  def handle_info({:row_action, "batch_cancel", %{"id" => id}}, socket),
    do: {:noreply, batch(socket, id, &MishkaCommerce.cancel_batch/2, &cancelled/2)}

  def handle_info({:stock_counted, groups, count}, socket) do
    words =
      gettext("The count is saved: {$variants} changed. Each one has a line in the log.",
        variants: Words.variants(count)
      )

    {:noreply, offer_undo(socket, :ok, words, {:groups, groups})}
  end

  def handle_info({:form_saved, :update, %Shelf{} = shelf}, socket) do
    %{current_user: user} = socket.assigns
    group_id = Ash.Resource.get_metadata(shelf, :group_id)
    now = Drawer.variant(shelf.id, user).shelf

    changed =
      gettext("{$variant}: now {$count} to sell.",
        variant: Words.variant(now),
        count: now.to_sell
      )

    words = join([changed, turned(socket.assigns.changing[:to_sell], now)])

    {:noreply, offer_undo(socket, :ok, words, {:groups, [{shelf.site_id, group_id}]})}
  end

  def handle_info({:form_saved, :create, %LowFromForm{} = form}, socket) do
    words =
      gettext("{$variant} counts as low from {$count} now.",
        variant: form.called,
        count: form.low_from
      )

    {:noreply, did(socket, :ok, words)}
  end

  def handle_info({:form_saved, :create, %MoveForm{} = form}, socket) do
    %{current_user: user, moving: moving} = socket.assigns
    site_id = form.site_id || moving.site_id || user.site_id

    words =
      gettext("{$units} of {$variant} moved. What the store can sell stays the same.",
        units: Words.units(form.units),
        variant: form.called
      )

    {:noreply, offer_undo(socket, :ok, words, {:groups, [{site_id, form.group_id}]})}
  end

  def handle_info({:form_saved, :create, %Batch{} = batch}, socket) do
    words =
      gettext("{$batch} is expected {$day}.",
        batch: batch.name,
        day: Localized.date(batch.expected_on, :MMMd)
      )

    {:noreply, did(socket, :ok, words)}
  end

  def handle_info({:form_saved, :create, %Location{} = place}, socket) do
    words =
      gettext("{$place} is a place of the store now. It is empty: fill it with Move stock.",
        place: place.name
      )

    {:noreply, offer_undo(socket, :ok, words, {:place_gone, place})}
  end

  def handle_info({:form_saved, :update, %Location{name: name}}, socket),
    do: {:noreply, did(socket, :ok, gettext("The place is called {$place} now.", place: name))}

  def handle_info({:toast_undo, undo}, socket), do: {:noreply, undo(socket, undo)}
  def handle_info(_message, socket), do: {:noreply, socket}

  defp turned(_before, %{live: false}), do: nil
  defp turned(_before, %{to_sell: 0}), do: gettext("It shows as sold out.")
  defp turned(0, _some), do: gettext("Buyers can order it again.")
  defp turned(_before, _some), do: nil

  defp join(sentences), do: sentences |> Enum.filter(&is_binary/1) |> Enum.join(" ")

  defp change(%{assigns: %{current_user: user}} = socket, id) do
    case Drawer.variant(id, user) do
      nil ->
        gone(socket)

      %{shelf: shelf} = variant ->
        socket
        |> assign(:changing, %{sub: Drawer.change_sub(variant, user), to_sell: shelf.to_sell})
        |> FormWindow.show(@windows.change, id)
    end
  end

  defp batch(%{assigns: %{current_user: user}} = socket, id, run, done) do
    with %Batch{} = batch <- Sheet.batch(id, user),
         {:ok, %Batch{} = changed} <- run.(batch, Reader.acting(user, batch.site_id)) do
      socket |> done.(%{batch | group_id: changed.group_id}) |> focus_on("commerce-stock-expect")
    else
      nil -> gone(socket)
      {:error, error} -> Toast.push(socket, :warn, Refusal.sentence(error))
    end
  end

  defp focus_on(socket, id) do
    %JS{ops: ops} = JS.focus(to: "#" <> id)
    push_event(socket, "gervaz:exec-js", %{target: id, js: JSON.encode!(ops)})
  end

  defp received(socket, batch) do
    words =
      gettext("{$batch} is on the shelf: {$units}.",
        batch: batch.name,
        units: Words.units(batch.units)
      )

    offer_undo(socket, :ok, words, {:batch, batch})
  end

  defp cancelled(socket, batch),
    do: did(socket, :info, gettext("{$batch} is not expected any more.", batch: batch.name))

  ## Undo

  defp undo(%{assigns: %{current_user: user}} = socket, {:groups, groups}) do
    answers =
      for {site_id, group_id} <- groups, do: Stock.undo(group_id, Reader.acting(user, site_id))

    undone(socket, answers)
  end

  defp undo(%{assigns: %{current_user: user}} = socket, {:batch, %{id: id, site_id: site_id}}) do
    opts = Reader.acting(user, site_id)

    answer =
      with {:ok, batch} <- MishkaCommerce.get_batch(id, opts),
           do: MishkaCommerce.undo_receive_batch(batch, opts)

    undone(socket, [answer])
  end

  defp undo(%{assigns: %{current_user: user}} = socket, {:place_back, place}),
    do:
      undone(socket, [MishkaCommerce.bring_place_back(place, Reader.acting(user, place.site_id))])

  defp undo(%{assigns: %{current_user: user}} = socket, {:place_gone, place}),
    do: undone(socket, [MishkaCommerce.remove_place(place, Reader.acting(user, place.site_id))])

  defp undone(socket, answers) do
    case Enum.find(answers, &match?({:error, _error}, &1)) do
      nil ->
        did(socket, :info, gettext("It is as it was before."))

      {:error, error} ->
        Failure.log("a change of the stock was not undone", :error, error, [])
        Toast.push(socket, :warn, Refusal.sentence(error))
    end
  end

  ## The tiles

  defp tiles(figures, all?) do
    [
      %{
        label: gettext("Units to sell"),
        value: Localized.number(figures.to_sell),
        note: gettext("in {$variants}", variants: Words.variants(figures.variants)),
        icon: "box",
        tone: :info,
        testid: "commerce-stock-tile-to-sell"
      },
      %{
        label: gettext("Held by open orders"),
        value: Localized.number(figures.held),
        note: gettext("paid or awaited, not shipped yet"),
        icon: "clock",
        tone: :warn,
        testid: "commerce-stock-tile-held"
      },
      %{
        label: gettext("Sold out"),
        value: Localized.number(figures.sold_out),
        note: low(figures),
        icon: "warn",
        tone: if(figures.sold_out > 0, do: :bad, else: :ok),
        testid: "commerce-stock-tile-sold-out"
      },
      %{
        label: gettext("On its way"),
        value: Localized.number(figures.coming),
        note: next(figures),
        icon: "truck",
        tone: :ok,
        testid: "commerce-stock-tile-coming"
      }
    ] ++ worth(figures.worth, all?)
  end

  defp low(%{sold_out: 0, low: 0}), do: gettext("nothing is low")
  defp low(%{low: 0}), do: gettext("nothing else is low")

  defp low(%{low: count}) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} more variant low}}\n* {{{$count} more variants low}}",
      count: count
    )
  end

  defp next(%{batches: 0}), do: gettext("no batch is expected")

  defp next(%{batches: count, next_in: days}) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} batch, {$when}}}\n* {{{$count} batches, the next {$when}}}",
      count: count,
      when: due(days)
    )
  end

  defp due(days) when days < 0, do: gettext("late")
  defp due(0), do: gettext("today")

  defp due(days),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{in {$count} day}}\n* {{in {$count} days}}",
        count: days
      )

  defp every_store(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} store. It keeps its own stock; the value at cost is in USD.}}\n* {{All {$count} stores. Each store keeps its own stock; the value at cost is summed in USD.}}",
      count: count
    )
  end

  defp worth(nil, _all?), do: []

  defp worth(%{money: money, without_rate: without}, all?) do
    [
      %{
        label: gettext("Stock at cost"),
        value: Amount.words(money),
        note: worth_note(without, all?),
        icon: "coin",
        tone: :mute,
        testid: "commerce-stock-tile-worth"
      }
    ]
  end

  defp worth_note(_none, false), do: gettext("what the shelf holds")
  defp worth_note(0, true), do: gettext("in USD, what the shelves hold")

  defp worth_note(count, true) do
    gettext(
      ".input {$count :number}\n.match $count\none {{in USD, without {$count} store that has no rate to it}}\n* {{in USD, without {$count} stores that have no rate to it}}",
      count: count
    )
  end

  defp mark_words("waiting") do
    gettext(
      "Only sold out variants that buyers left their email for. Receiving a batch tells them that it is back."
    )
  end

  defp mark_words(_reorder) do
    gettext(
      "Only variants of live products that are low or sold out with no batch on its way. Expect a batch for them, or let them run out."
    )
  end

  defp ways do
    [
      %{value: "all", label: gettext("All")},
      %{value: "hand", label: gettext("By hand")},
      %{value: "orders", label: gettext("Orders")}
    ]
  end

  defp places_words([shop]),
    do: gettext("{$place} is the one place of this store.", place: shop.name)

  defp places_words([_shop, _another | _more] = places) do
    gettext("The places of this store are {$places}. Every place counts as stock to sell.",
      places: places |> Enum.map(& &1.name) |> Bidi.isolated() |> Localized.list()
    )
  end

  defp places_words(_every_store),
    do:
      gettext(
        "Each store keeps its stock in its own places. Every place counts as stock to sell."
      )

  attr(:sets, :integer, required: true)

  defp foot(assigns) do
    ~H"""
    <p class="m-0 border-t border-[#f0efea] px-5 py-3 text-[11.5px] font-medium text-[#6f6d68] max-[980px]:px-0">
      {gettext(
        "To sell is what a buyer can order now; on the shelf is that plus what open orders hold."
      )}
      <span :if={@sets > 0}>
        {gettext("A set counts through its parts, so it adds no units of its own.")}
      </span>
    </p>
    """
  end
end
