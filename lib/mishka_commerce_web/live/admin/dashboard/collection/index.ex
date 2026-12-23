# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Collection.Index do
  @moduledoc """
  One collection, `/admin/dashboard/commerce/collections/:id` (#33): its rules and what they come to, the products in it in
  the order of the site, where it is shown, and its names.

    * **The products** are `MishkaCommerce.Catalogue.CollectionRow`. One kept by hand has arrows and a cross on each; one the
      rules fill has neither, as a product leaves it by changing.
    * **What a press does** is `MishkaCommerceWeb.Parts.Catalogue.CollectionMoves`, each with an Undo.
    * **The three windows** add products (`MishkaCommerce.Catalogue.AddForm`) or rules (`MishkaCommerce.Catalogue.RuleForm`), and
      change the names (`MishkaCommerce.Catalogue.Fragments.CollectionForm`).

  A master on All stores opens a collection of any store, and what they change is changed there. One of another store, one that
  is deleted and one that never was are the same "not here".

  `commerce:collection:side` takes a plugin's cards, each given the collection as its record.

  TODO: "View on the site" comes with the storefront, and "Sales in 30 days" with the orders lane.

  Any product may come in or go out of it, so the page reads its list again, at most once for a burst. A list that leaves the
  page, as another order or a delete takes it away, is not read again: its read would be stopped half way. What is counted comes
  after the page is drawn, and again at most once a minute (`MishkaCommerceWeb.Shared.Counting`): the news of a product changes the
  answers and not the questions, which are put anew only when the collection itself changed.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.collection")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, RecordPage, Windows}

  alias MishkaCommerce.Catalogue.{
    AddForm,
    Collection,
    CollectionFile,
    CollectionRow,
    Collections,
    RuleForm
  }

  alias MishkaCommerce.Events
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerceWeb.{Components, Slots, UIAdapter}

  alias MishkaCommerceWeb.Parts.Catalogue.{CollectionCards, CollectionMoves, CollectionPanels}
  alias MishkaCommerceWeb.Parts.Offers.Words

  alias MishkaCommerceWeb.Shared.{Counting, FormWindow, LiveSwitch, StoreName}
  alias MishkaGervaz.Table.Web.Live
  alias MishkaGervaz.Toast

  @list "commerce-collection-table"
  @add "commerce-collection-add"
  @rule "commerce-collection-rule"
  @words "commerce-collection-words"
  @switches %{"in_menu" => :in_menu, "on_home" => :on_home, "hidden" => :hidden}
  @sorts Map.new([:by_hand, :best, :newest, :price_up, :price_down, :name], &{to_string(&1), &1})
  @asked_of [:id, :match, :rules, :sort, :hidden]
  @matches %{"all" => :all, "any" => :any}

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Collection"),
        id: id,
        collection: nil,
        add: @add,
        rule: @rule,
        words: @words
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> Counting.attach()
      |> LiveSwitch.tables(["products", "stock", "plugins"], &heard/1)
      |> found()

    {:ok, new_socket}
  end

  defp found(%{assigns: %{id: id, current_user: user}} = socket) do
    case CollectionMoves.find(id, user) do
      nil -> assign(socket, :collection, nil)
      collection -> about(socket, collection, user)
    end
  end

  defp about(socket, %{site_id: site_id} = collection, user) do
    socket
    |> assign(
      collection: collection,
      page_title: collection.name,
      list: "#{@list}-#{by(collection)}",
      user: AdminSite.acting(user, site_id),
      store: StoreName.of(site_id),
      made_at: TimeZones.at(collection.inserted_at, site_id)
    )
    |> counted(collection)
  end

  defp counted(socket, collection) do
    asked_of = Map.take(collection, @asked_of)
    if socket.assigns[:asked_of] == asked_of, do: socket, else: ask(socket, collection, asked_of)
  end

  defp ask(socket, collection, asked_of) do
    socket
    |> assign(:asked_of, asked_of)
    |> Counting.ask(:holds, fn -> holds(collection) end)
    |> Counting.ask(:fits, fn -> fits(collection) end)
    |> Counting.ask(:outside, fn -> Collections.just_outside(collection) end)
  end

  defp holds(collection),
    do: %{
      count: Collections.count(collection),
      shown: Collections.count(collection, :shown)
    }

  defp fits(%{kind: :rule} = collection), do: Collections.fits(collection)
  defp fits(_by_hand), do: nil

  defp heard(socket), do: socket |> read_again() |> Counting.again()
  defp all_again(socket), do: socket |> read_again() |> Counting.now()

  defp read_again(%{assigns: before} = socket) do
    %{assigns: now} = new_socket = found(socket)
    if same_list?(before, now), do: send_update(Live, id: now.list, gervaz_refresh: true)
    new_socket
  end

  defp same_list?(_before, %{collection: nil}), do: false
  defp same_list?(before, now), do: before[:list] == now.list

  ## The buttons

  @impl true
  def handle_event("switch", %{"switch" => switch, "on" => on}, socket)
      when is_map_key(@switches, switch) and on in ["true", "false"],
      do:
        {:noreply,
         pressed(socket, &CollectionMoves.turn(&1, @switches[switch], on == "true", &2))}

  def handle_event("sort", %{"option" => sort}, socket) when is_map_key(@sorts, sort),
    do: {:noreply, pressed(socket, &CollectionMoves.arrange(&1, %{sort: @sorts[sort]}, &2))}

  def handle_event("match", %{"option" => match}, socket) when is_map_key(@matches, match),
    do: {:noreply, pressed(socket, &CollectionMoves.arrange(&1, %{match: @matches[match]}, &2))}

  def handle_event("drop_rule", %{"rule" => rule}, socket) when is_binary(rule) do
    case JSON.decode(rule) do
      {:ok, %{} = rule} -> {:noreply, pressed(socket, &CollectionMoves.drop_rule(&1, rule, &2))}
      _hostile -> {:noreply, socket}
    end
  end

  def handle_event("copied", _params, socket),
    do: {:noreply, Toast.push(socket, :ok, gettext("The address is copied."))}

  def handle_event("ask_remove", _params, %{assigns: %{collection: %{} = collection}} = socket) do
    confirm = [
      title: gettext("Delete {$name}?", name: collection.name),
      body:
        gettext("Its page and its entry in the menu go. The products stay as they are.") <>
          Words.only_for(collection),
      tone: :danger,
      confirm_label: gettext("Delete it")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, "remove")}
  end

  def handle_event("remove", _params, socket),
    do: {:noreply, pressed(socket, &CollectionMoves.remove/2)}

  def handle_event(_another, _params, socket), do: {:noreply, socket}

  defp pressed(%{assigns: %{id: id, current_user: user}} = socket, move),
    do: told(socket, move.(id, user))

  defp told(socket, {tone, words, opts}),
    do: socket |> all_again() |> Toast.push(tone, words, opts)

  ## What the list and the forms tell the page

  @impl true
  def handle_info({:commerce, _area, _moment, _about} = message, socket),
    do: {:noreply, LivePage.heard_row(socket, message, %{}, &heard/1)}

  def handle_info({:row_action, "move", %{"id" => product, "to" => to}}, socket)
      when is_integer(to),
      do: {:noreply, pressed(socket, &CollectionMoves.place(&1, product, to, &2))}

  def handle_info({:row_action, "take_out", %{"id" => product}}, socket),
    do: {:noreply, pressed(socket, &CollectionMoves.take_out(&1, product, &2))}

  def handle_info({:form_saved, :create, %form{} = added}, socket)
      when form in [AddForm, RuleForm],
      do: {:noreply, told(socket, CollectionMoves.added(added))}

  def handle_info(
        {:form_saved, :update, %Collection{id: id} = now},
        %{assigns: %{collection: %{id: id} = before}} = socket
      ),
      do: {:noreply, told(socket, CollectionMoves.renamed(before, now))}

  def handle_info({:toast_undo, undo}, socket),
    do: {:noreply, told(socket, CollectionMoves.take_back(undo, socket.assigns.current_user))}

  def handle_info(_message, socket), do: {:noreply, socket}

  ## The words of the page

  defp under(%{note: note}, made, store) do
    from =
      gettext("A collection of {$store}, made {$date}.", store: store, date: Localized.date(made))

    [note, from] |> Enum.reject(&(&1 in [nil, ""])) |> Enum.join(" ")
  end

  defp empty?(holds), do: match?(%{count: {:exact, 0}}, holds)

  defp by(%{kind: :rule}), do: "rule"
  defp by(%{sort: :by_hand}), do: "hand"
  defp by(_sorted), do: "sorted"
end
