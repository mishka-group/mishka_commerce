# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Product.Index do
  @moduledoc """
  One product of the store, `/admin/dashboard/commerce/products/:id` (#30).

    * **Its variants** are the table of `MishkaCommerce.Catalogue.Variant`, kept to this product. A press on Open shows a
      variant in a drawer, and "Edit in a grid" types over the prices and the shelf.
    * **The cards** (`MishkaCommerceWeb.Parts.Catalogue.ProductCards`) are drawn from one read of the product
      (`MishkaCommerce.Catalogue.ProductSheet`), which runs again when a product or its stock changes.
    * **What a press does** is `MishkaCommerceWeb.Parts.Catalogue.Moves`, as on the page Products.

  A master on All stores opens a product of any store, and what they change is changed there. A user of a store who opens
  one of another store is told that it is not here, the same words as for one that never was.

  Five places take a plugin's parts: `commerce:product:actions`, `commerce:product:main`, `commerce:product:timeline`,
  `commerce:product:side`, and `commerce:mobile:product`, under the head on a phone.

  TODO: the custom fields come with their lane, "View on the site"
  with the storefront, and "Ask Automation" with the job that writes a product's words.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.product")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, Panel, RecordPage, Windows}
  alias MishkaCommerce.Catalogue.{Collections, ProductExport, ProductSheet, Variant}
  alias MishkaCommerce.Catalogue.Helpers.{History, Stores}
  alias MishkaCommerce.Helpers.{Bidi, TimeZones}
  alias MishkaCommerceWeb.{Components, Design, ProductExportController, Slots, UIAdapter}

  alias MishkaCommerceWeb.Parts.Catalogue.{
    Moves,
    ProductCards,
    ProductRow,
    ProductWords,
    VariantCells
  }

  alias MishkaCommerceWeb.Parts.Orders.OrdersOf
  alias MishkaCommerceWeb.Shared.{LiveSwitch, Pages, Refusal, StoreName}
  alias MishkaCommerceWeb.Templates.EditGrid.Leaving
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @products "/admin/dashboard/commerce/products"
  @orders "commerce-product-orders"
  @lines 8
  @beside 8

  @impl true
  def mount(_params, _session, socket) do
    new_socket =
      socket
      |> assign(product: nil, products: @products, orders: @orders)
      |> Ask.attach()
      |> Leaving.attach()
      |> Windows.attach()
      |> LiveSwitch.tables(["products", "stock", "orders"], &heard/1)
      |> Toast.attach()

    {:ok, new_socket}
  end

  @impl true
  def handle_params(%{"id" => id}, _uri, socket) do
    new_socket = socket |> assign(id: id) |> load()
    {:noreply, new_socket}
  end

  defp heard(socket) do
    send_update(Table, id: @orders, gervaz_refresh: true)
    load(socket)
  end

  defp load(%{assigns: %{id: id, current_user: user}} = socket) do
    case ProductSheet.read(id, user) do
      {:ok, product} ->
        socket
        |> assign(
          product: product,
          same: same(product),
          sold: OrdersOf.of_product(product, user, currency(product)),
          page_title: ProductRow.name(product),
          store: StoreName.of(product.site_id),
          added_at: TimeZones.at(product.inserted_at, product.site_id),
          facts: Map.get(Stores.facts([product.site_id]), product.site_id, %{})
        )
        |> Panel.read(:happened, fn -> {:ok, History.last(product, user, @lines)} end)

      :none ->
        assign(socket, product: nil, page_title: gettext("Product"))
    end
  end

  defp currency(%{site_id: site_id}),
    do: MishkaCommerce.store_profile!(tenant: site_id, authorize?: false).currency

  defp same(%{related_way: :hand}), do: []
  defp same(product), do: Collections.beside(product, @beside)

  @impl true
  def handle_event("product_status", %{"to" => to}, %{assigns: %{product: %{id: id}}} = socket) do
    new_socket = socket |> status(to, id) |> load()
    {:noreply, new_socket}
  end

  def handle_event(
        "product_language",
        %{"language" => language, "state" => state},
        %{assigns: %{product: %{}}} = socket
      )
      when state in ["live", "draft"] do
    new_socket = socket |> language(language, state, true) |> load()
    {:noreply, new_socket}
  end

  def handle_event("commerce_part", %{"key" => key} = params, socket),
    do: {:noreply, Slots.handle("commerce:product:actions", key, socket, params)}

  def handle_event(_another, _params, socket), do: {:noreply, socket}

  defp status(socket, "live", id), do: Moves.run(socket, :publish, [id])
  defp status(socket, "draft", id), do: Moves.ask(socket, :unpublish, id)
  defp status(socket, "restore", id), do: Moves.run(socket, :restore, [id])
  defp status(socket, "copy", id), do: Moves.ask(socket, :duplicate, id)
  defp status(socket, _unknown, _id), do: socket

  defp language(%{assigns: %{product: product, current_user: user}} = socket, code, state, undo?) do
    opts = [tenant: product.site_id, actor: user]

    case MishkaCommerce.set_product_language(product, code, state, opts) do
      {:ok, _product} ->
        undo = undo? && [undo: {:product_language, code, other(state)}]
        Toast.push(socket, :ok, language_words(state, socket.assigns, code), undo || [])

      {:error, error} ->
        Toast.push(socket, :warn, Refusal.sentence(error))
    end
  end

  defp other("live"), do: "draft"
  defp other("draft"), do: "live"

  defp language_words("live", %{page_title: name}, code),
    do: gettext("{$name} is live in {$language}.", name: name, language: Languages.name(code))

  defp language_words("draft", %{page_title: name, product: %{site_id: site_id}}, code) do
    [main | _others] = Languages.site(site_id)

    gettext(
      "{$name} is a draft in {$language}: buyers who read it see the text in {$main}.",
      name: name,
      language: Languages.name(code),
      main: Languages.name(main)
    )
  end

  @impl true
  def handle_info({:commerce, _area, _moment, _about} = message, socket),
    do: {:noreply, LivePage.heard_row(socket, message, %{}, &load/1)}

  def handle_info({:toast_undo, {:product_moves, moves}}, socket) do
    new_socket = socket |> Moves.undo(moves) |> load()
    {:noreply, new_socket}
  end

  def handle_info(
        {:toast_undo, {:product_language, code, state}},
        %{assigns: %{product: %{}}} = socket
      ) do
    new_socket = socket |> language(code, state, false) |> load()
    {:noreply, new_socket}
  end

  def handle_info({:commerce_grid, :saved, ids}, socket) do
    new_socket = socket |> Toast.push(:ok, VariantCells.saved(length(ids))) |> load()
    {:noreply, new_socket}
  end

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp export(%{id: id, site_id: site_id}) do
    columns = Enum.map(ProductExport.columns(), &elem(&1, 1))
    ProductExportController.path(%{columns: columns, filters: %{}, ids: [id]}, site_id)
  end

  defp subtitle(%{listed: %{line: line, other: other}}),
    do: Bidi.dotted([other, line])
end
