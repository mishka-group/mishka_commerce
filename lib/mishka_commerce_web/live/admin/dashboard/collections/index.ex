# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Collections.Index do
  @moduledoc """
  The collections of a store, `/admin/dashboard/commerce/collections` (#32): groups of products, each a page of the site.

    * **The gallery** is `MishkaCommerce.Catalogue.Fragments.CollectionList`, one card for each collection, and what it holds
      counted once the cards are there (`MishkaCommerceWeb.Shared.Counting`).
    * **In the menu of the site** is `MishkaCommerce.Catalogue.MenuEntry`, in the order buyers see. On All stores a master picks
      a store first, as each has a menu of its own.
    * **What a rule can look at** lists the built-in fields and those of `commerce:collections:rules`.
    * **New collection** is `MishkaCommerce.Catalogue.Fragments.CollectionForm`.

  **Import / Export** is `MishkaCommerce.Io.Maps.Collections`.

  Any product may move the count of any collection, so the page reads its cards again, at most once for a burst, and counts
  again at most once a minute.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.collections")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, Windows}

  alias MishkaCommerce.Catalogue.{
    Collection,
    CollectionFields,
    Collections,
    MenuEntry
  }

  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.{Components, UIAdapter}
  alias MishkaCommerceWeb.Parts.Catalogue.{CollectionCards, CollectionMoves}
  alias MishkaCommerceWeb.Shared.{Counting, FormWindow, IoPage, LiveSwitch, StoreName}
  alias MishkaGervaz.Table.Web.{Live, UrlSync}
  alias MishkaGervaz.Toast

  @list "commerce-collections-table"
  @menu "commerce-collections-menu"
  @new "commerce-collection-new"

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Collections"),
        store: StoreName.of(user.site_id),
        list: @list,
        menu: @menu,
        new: @new,
        defaults: %{site_id: user.site_id},
        fields: CollectionFields.all(user.site_id)
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> IoPage.attach("collections")
      |> Toast.attach()
      |> Counting.attach()
      |> LiveSwitch.tables(["products", "stock", "plugins"], &heard/1)
      |> counted()
      |> Counting.ask(:loose, fn -> user |> Reader.opts() |> Collections.loose() end)

    {:ok, new_socket}
  end

  @impl true
  def handle_params(params, uri, socket),
    do: {:noreply, assign(socket, :url_state, UrlSync.decode(params, uri, Collection))}

  defp counted(%{assigns: %{current_user: user}} = socket),
    do: assign(socket, :numbers, Collections.counts(user))

  defp heard(socket), do: socket |> read_again() |> Counting.again()
  defp all_again(socket), do: socket |> read_again() |> Counting.now()

  defp read_again(%{assigns: %{current_user: user}} = socket) do
    for id <- [@list | if(user.site_id, do: [@menu], else: [])],
        do: send_update(Live, id: id, gervaz_refresh: true)

    socket |> assign(:fields, CollectionFields.all(user.site_id)) |> counted()
  end

  @impl true
  def handle_event(_event, _params, socket), do: {:noreply, socket}

  @impl true
  def handle_info({:commerce, _area, _moment, _about} = message, socket),
    do: {:noreply, LivePage.heard_row(socket, message, %{}, &heard/1)}

  def handle_info({:row_action, "move", %{"list" => @menu, "id" => id, "to" => to}}, socket)
      when is_integer(to),
      do: {:noreply, told(socket, CollectionMoves.in_menu(id, to, socket.assigns.current_user))}

  def handle_info({:form_saved, :create, %Collection{} = collection}, socket) do
    link = [navigate: CollectionCards.path(collection), link_label: gettext("Open it")]

    new_socket =
      socket |> all_again() |> Toast.push(:ok, CollectionMoves.created(collection), link)

    {:noreply, new_socket}
  end

  def handle_info({:toast_undo, undo}, socket),
    do: {:noreply, told(socket, CollectionMoves.take_back(undo, socket.assigns.current_user))}

  def handle_info(_message, socket), do: {:noreply, socket}

  defp told(socket, {tone, words, opts}),
    do: socket |> all_again() |> Toast.push(tone, words, opts)

  ## The words of the page

  defp tiles(numbers, loose) do
    [
      %{
        label: gettext("Collections"),
        value: Localized.number(numbers.all),
        note: hidden(numbers.hidden),
        icon: "layers",
        tone: :info,
        testid: "commerce-collections-tile-all"
      },
      %{
        label: gettext("Kept by hand"),
        value: Localized.number(numbers.hand),
        note: gettext("you pick and order them"),
        icon: "edit",
        tone: :mute,
        testid: "commerce-collections-tile-hand"
      },
      %{
        label: gettext("Automatic"),
        value: Localized.number(numbers.rule),
        note: gettext("a rule fills them"),
        icon: "bolt",
        tone: :blue,
        testid: "commerce-collections-tile-rule"
      },
      loose(loose)
    ]
  end

  defp hidden(0), do: gettext("all on the site")
  defp hidden(count), do: gettext("{$count} hidden from the site", count: count)

  defp loose(nil) do
    %{
      label: gettext("Live products in none"),
      value: "…",
      note: gettext("being counted"),
      icon: "search",
      tone: :mute,
      testid: "commerce-collections-tile-loose"
    }
  end

  defp loose({:exact, 0}) do
    %{
      label: gettext("Live products in none"),
      value: Localized.number(0),
      note: gettext("every product has a page to be found on"),
      icon: "check",
      tone: :ok,
      testid: "commerce-collections-tile-loose"
    }
  end

  defp loose(count) do
    %{
      label: gettext("Live products in none"),
      value: CollectionCards.number(count),
      note: gettext("found by search only"),
      icon: "search",
      tone: :warn,
      testid: "commerce-collections-tile-loose"
    }
  end

  defp loose?(count), do: count not in [nil, {:exact, 0}]

  defp loose_words({:at_least, count}),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count}+ product in no collection}}\n* {{{$count}+ products in no collection}}",
        count: count
      )

  defp loose_words({:exact, count}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} product in no collection}}
      *   {{{$count} products in no collection}}\
      """,
      count: count
    )
  end
end
