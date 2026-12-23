# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Products.Index do
  @moduledoc """
  Every product of the store, `/admin/dashboard/commerce/products` (#29).

    * **The list** is the table of `MishkaCommerce.Catalogue.Product`, as rows or as a gallery, with its tabs, the tiles over it
      and the counts of the ready views from one count.
    * **The price grid**, `?grid=on`, is the table of `MishkaCommerce.Catalogue.Variant`: a row for each variant, its prices, the
      number on the shelf and the status typed over and saved together. Its filters are the list's, by the same names in the
      address.
    * **What a press does to products** is `MishkaCommerceWeb.Parts.Catalogue.Moves`, up to a hundred at once, each with an Undo.
    * **Export** hands over what the filters show, or the ticked rows, as a file.

  A master on All stores sees the store of each row, and a change is made in the row's own store. Three places take a plugin's
  parts: `commerce:products:filters`, `commerce:products:columns` and `commerce:products:grid_columns`.

  "Add to a collection" puts the ticked rows at the end of one kept by hand (`MishkaCommerce.Catalogue.AddForm`).

  TODO: "Best selling first", "Units sold" and sales in money come with the orders lane; Import with lane 8.1.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.products")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.Catalogue
  alias MishkaCommerce.Catalogue.{AddForm, Collections, Product, ProductExport, Variant}
  alias MishkaCommerce.Store.IoRequest
  alias MishkaCommerceWeb.{Components, ProductExportController, UIAdapter}

  alias MishkaCommerceWeb.Parts.Catalogue.{
    CollectionCards,
    CollectionMoves,
    Moves,
    ProductTiles,
    VariantCells
  }

  alias MishkaCommerceWeb.Shared.{FormWindow, IoForm, LiveSwitch, Pages, SavedViews, StoreName}
  alias MishkaCommerceWeb.Templates.EditGrid
  alias MishkaCommerceWeb.Templates.EditGrid.Leaving
  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Table.Web.UrlSync
  alias MishkaGervaz.Toast

  @table "commerce-products-table"
  @grid "commerce-products-grid"
  @collect "commerce-products-collect"

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Products"),
        site_name: StoreName.of(user.site_id),
        ids: %{table: @table, grid: @grid, collect: @collect},
        grid?: false,
        ticked: nil,
        into: %{},
        export: %{all: 0, shown: nil, filters: %{}},
        download: nil
      )
      |> Ask.attach()
      |> Leaving.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> SavedViews.attach(page: "products", all: gettext("Every product"), ready: ready())
      |> LiveSwitch.tables("products", & &1)
      |> Toast.attach()

    {:ok, new_socket}
  end

  defp ready do
    [
      %{
        name: gettext("Running low"),
        note: gettext("Low or sold out, the least stock first."),
        filters: %{"state" => "low", "order" => "stock"},
        counted: "low"
      },
      %{
        name: gettext("Drafts"),
        note: gettext("Not on the site yet, the newest first."),
        filters: %{"state" => "draft"},
        counted: "draft"
      },
      %{
        name: gettext("Buyers wait for it"),
        note: gettext("Sold out, and buyers asked to be told when it is back."),
        filters: %{"mark" => "waiting"},
        counted: "waiting"
      },
      %{
        name: gettext("In no collection"),
        note: gettext("Live, and found by search only."),
        filters: %{"state" => "live", "collection" => "none"},
        counted: "loose"
      },
      %{
        name: gettext("Sets"),
        note: gettext("Products made of other products."),
        filters: %{"mark" => "sets"},
        counted: "sets"
      }
    ]
  end

  @impl true
  def handle_params(params, uri, socket) do
    grid? = params["grid"] == "on"
    resource = if grid?, do: Variant, else: Product

    new_socket =
      assign(socket, grid?: grid?, uri: uri, url_state: UrlSync.decode(params, uri, resource))

    {:noreply, new_socket}
  end

  @impl true
  def handle_event("products_grid", _params, %{assigns: %{grid?: grid?}} = socket),
    do: {:noreply, push_patch(socket, to: turned(socket.assigns.uri, not grid?))}

  def handle_event("products_export", %{"shown" => shown, "filters" => filters}, socket)
      when is_map(filters),
      do: {:noreply, export(socket, shown, filters, nil)}

  def handle_event(_another, _params, socket), do: {:noreply, socket}

  # The same address with the grid on or off: the filters stay, the list's own look and page do not.
  defp turned(uri, on?) do
    %{path: path, query: query} = URI.parse(uri)

    query =
      (query || "")
      |> URI.decode_query()
      |> Map.drop(["grid", "products_page"])
      |> Map.merge(if(on?, do: %{"grid" => "on"}, else: %{}))

    if query == %{}, do: path, else: path <> "?" <> URI.encode_query(query)
  end

  # The window opens at once, and what it offers is what the list shows at that moment.
  defp export(socket, shown, filters, ticked) do
    assign(socket,
      ticked: ticked,
      export: %{shown: is_integer(shown) && shown, filters: filters, all: all(socket)}
    )
  end

  defp all(%{assigns: %{current_user: user}}), do: Catalogue.count(user)

  @impl true
  def handle_info({:row_action, event, %{"id" => id}}, socket) when is_binary(id),
    do: {:noreply, Moves.event(socket, event, id)}

  def handle_info({:products_picked, :export, :too_many}, socket),
    do: {:noreply, Moves.run(socket, :export, :too_many)}

  def handle_info({:products_picked, :export, ids}, socket) do
    new_socket =
      socket
      |> export(nil, %{}, ids)
      |> FormWindow.show("commerce-products-io-form")

    {:noreply, new_socket}
  end

  def handle_info({:products_picked, :collection, ids}, socket) when is_list(ids),
    do: {:noreply, into_collection(socket, ids)}

  def handle_info({:products_picked, move, ids}, socket) do
    new_socket = Moves.run(socket, move, ids)
    if is_list(ids), do: Table.touch(@table, ids)
    {:noreply, new_socket}
  end

  def handle_info({:toast_undo, {:product_moves, moves}}, socket) do
    new_socket = Moves.undo(socket, moves)
    Table.reorder(@table, Moves.records(moves, socket.assigns.current_user))
    {:noreply, new_socket}
  end

  def handle_info({:toast_undo, {:collection_take_out, _id, ids} = undo}, socket) do
    new_socket = told(socket, CollectionMoves.take_back(undo, socket.assigns.current_user))
    Table.touch(@table, ids)
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :create, %AddForm{added: added} = form}, socket) do
    new_socket = told(socket, CollectionMoves.added(form))
    Table.touch(@table, added)
    {:noreply, new_socket}
  end

  def handle_info({:commerce_grid, :saved, ids}, socket),
    do: {:noreply, Toast.push(socket, :ok, VariantCells.saved(length(ids)))}

  def handle_info({:form_saved, :create, %IoRequest{} = request}, socket) do
    %{export: export, ticked: ticked, current_user: user} = socket.assigns

    wanted = %{
      columns: request.columns,
      filters: if(request.rows == :shown, do: export.filters, else: %{}),
      ids: if(request.rows == :ticked, do: ticked)
    }

    new_socket =
      socket
      |> assign(:download, ProductExportController.path(wanted, user.site_id))
      |> Toast.push(:ok, gettext("The file is on its way to your downloads."))

    {:noreply, new_socket}
  end

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp told(socket, {tone, words, opts}), do: Toast.push(socket, tone, words, opts)

  defp into_collection(%{assigns: %{current_user: user}} = socket, ids) do
    case Moves.store(ids, user) do
      :none ->
        Toast.push(socket, :warn, gettext("Those products are not here any more."))

      :several ->
        Toast.push(
          socket,
          :warn,
          gettext("A collection is of one store. Tick products of one store, then add them.")
        )

      site_id ->
        if Collections.names(site_id, :hand) == [],
          do: no_collection(socket),
          else:
            socket
            |> assign(:into, %{site_id: site_id, product_ids: ids})
            |> FormWindow.show(@collect)
    end
  end

  defp no_collection(socket) do
    Toast.push(
      socket,
      :warn,
      gettext("The store has no collection kept by hand yet. Make one first."),
      navigate: CollectionCards.path(),
      link_label: gettext("Open Collections")
    )
  end

  defp views(views, state) do
    counts = ProductTiles.counts(state) || %{}
    %{views | ready: Enum.map(views.ready, &Map.put(&1, :count, counts[&1.counted]))}
  end

  defp mark_words("sets") do
    gettext(
      "Only products that are a set of other products. A set can sell what its parts allow, and an order takes the parts off the shelf."
    )
  end

  defp mark_words(_waiting) do
    gettext(
      "Only products with a sold out variant that buyers left their email for. Receive a batch on the Stock page and they are told it is back."
    )
  end

  defp exported(state) do
    %{shown: Shared.table_counts(state).total, filters: SavedViews.filters(state)}
  end
end
