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

  Any product may come in or go out of it, so the page reads all again, at most once for a burst.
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

  alias MishkaCommerceWeb.Shared.{FormWindow, LiveSwitch, StoreName}
  alias MishkaGervaz.Table.Web.Live
  alias MishkaGervaz.Toast

  @list "commerce-collection-table"
  @add "commerce-collection-add"
  @rule "commerce-collection-rule"
  @words "commerce-collection-words"
  @switches %{"in_menu" => :in_menu, "on_home" => :on_home, "hidden" => :hidden}
  @sorts Map.new([:by_hand, :best, :newest, :price_up, :price_down, :name], &{to_string(&1), &1})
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
      |> LiveSwitch.tables(["products", "stock", "plugins"], &all_again/1)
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
    assign(socket,
      collection: collection,
      page_title: collection.name,
      list: "#{@list}-#{by(collection)}",
      user: AdminSite.acting(user, site_id),
      store: StoreName.of(site_id),
      made_at: TimeZones.at(collection.inserted_at, site_id),
      fits: fits(collection),
      outside: Collections.just_outside(collection)
    )
  end

  defp fits(%{kind: :rule} = collection), do: Collections.fits(collection)
  defp fits(_by_hand), do: nil

  defp all_again(socket) do
    if list = socket.assigns[:list], do: send_update(Live, id: list, gervaz_refresh: true)
    found(socket)
  end

  ## The buttons

  @impl true
  def handle_event("switch", %{"switch" => switch}, socket) when is_map_key(@switches, switch),
    do: {:noreply, pressed(socket, &CollectionMoves.turn(&1, @switches[switch], &2))}

  def handle_event("sort", %{"option" => sort}, socket) when is_map_key(@sorts, sort),
    do: {:noreply, pressed(socket, &CollectionMoves.arrange(&1, %{sort: @sorts[sort]}, &2))}

  def handle_event("match", %{"option" => match}, socket) when is_map_key(@matches, match),
    do: {:noreply, pressed(socket, &CollectionMoves.arrange(&1, %{match: @matches[match]}, &2))}

  def handle_event("drop_rule", %{"index" => index}, socket) do
    case Integer.parse(index) do
      {index, ""} when index >= 0 ->
        {:noreply, pressed(socket, &CollectionMoves.drop_rule(&1, index, &2))}

      _hostile ->
        {:noreply, socket}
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
    do: {:noreply, LivePage.heard_row(socket, message, %{}, &all_again/1)}

  def handle_info({:row_action, "move", %{"id" => product, "to" => to}}, socket)
      when is_integer(to),
      do: {:noreply, pressed(socket, &CollectionMoves.place(&1, product, to, &2))}

  def handle_info({:row_action, "take_out", %{"id" => product}}, socket),
    do: {:noreply, pressed(socket, &CollectionMoves.take_out(&1, product, &2))}

  def handle_info({:form_saved, :create, %form{} = added}, socket)
      when form in [AddForm, RuleForm],
      do: {:noreply, told(socket, CollectionMoves.added(added))}

  def handle_info(
        {:form_saved, :update, %Collection{id: id, name: name}},
        %{assigns: %{collection: %{id: id} = before}} = socket
      ) do
    undo = {:collection_words, id, Map.take(before, [:name, :note, :texts])}
    {:noreply, told(socket, {:ok, renamed(before.name, name), undo: undo})}
  end

  def handle_info({:toast_undo, undo}, socket),
    do: {:noreply, told(socket, CollectionMoves.take_back(undo, socket.assigns.current_user))}

  def handle_info(_message, socket), do: {:noreply, socket}

  defp renamed(same, same), do: gettext("\"{$name}\" is saved.", name: same)

  defp renamed(old, new),
    do:
      gettext("{$old} is called \"{$new}\" now. Its address stays the same.", old: old, new: new)

  ## The words of the page

  defp under(%{note: note}, made, store) do
    from =
      gettext("A collection of {$store}, made {$date}.", store: store, date: Localized.date(made))

    [note, from] |> Enum.reject(&(&1 in [nil, ""])) |> Enum.join(" ")
  end

  defp by(%{kind: :rule}), do: "rule"
  defp by(%{sort: :by_hand}), do: "hand"
  defp by(_sorted), do: "sorted"
end
