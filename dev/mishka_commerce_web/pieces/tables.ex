# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Pieces.Tables do
  @moduledoc """
  The tables' half of the pieces page. `?look=empty` and `?look=error` show every list with no row and
  with a read that failed.
  """

  use Phoenix.LiveView
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCommerceWeb.Pieces, only: [piece: 1, shell: 1]

  alias MishkaCmsCoreWeb.Live.Admin.Windows
  alias MishkaCommerceWeb.Components

  alias MishkaCommerceWeb.Pieces.{
    Card,
    Event,
    History,
    Line,
    Mail,
    Order,
    Parcel,
    Product,
    Samples,
    Step
  }

  alias MishkaCommerceWeb.Shared.{AskButton, IoButton, IoForm, LiveSwitch, SavedViews}
  alias MishkaCommerceWeb.Templates.MiniRows
  alias MishkaGervaz.Table.Web.Live
  alias MishkaGervaz.Toast

  @impl true
  def mount(params, _session, socket) do
    new_socket =
      socket
      |> assign(page_title: "Pieces", look: params["look"], heard: nil)
      |> Windows.attach()
      |> SavedViews.attach(
        page: "pieces",
        all: gettext("Every product"),
        ready: [
          %{name: "Drafts", filters: %{"state" => "draft"}, count: 2, note: "Not in the shop yet"}
        ]
      )
      |> LiveSwitch.tables("pieces", & &1)

    {:ok, new_socket}
  end

  @impl true
  def handle_event(event, params, socket),
    do: {:noreply, assign(socket, :heard, "#{event} #{inspect(params)}")}

  @impl true
  def handle_info({:row_action, "move", %{"list" => list, "id" => id, "to" => to}}, socket) do
    Samples.move(id, to)

    for {table, resource} <- [{"pieces-steps", Step}, {"pieces-lines", Line}],
        do: Live.reorder(table, Samples.record(resource, :steps, id))

    {:noreply, assign(socket, :heard, "#{list} #{id} #{to}")}
  end

  def handle_info({:row_action, "switch", %{"id" => "product-" <> _ = id, "on" => on?}}, socket) do
    Samples.change(:products, id, %{state: (on? && :live) || :hidden})
    Live.touch("pieces-products", id)
    {:noreply, socket}
  end

  def handle_info({:row_action, "switch", %{"id" => "mail-" <> _ = id, "on" => on?}}, socket) do
    Samples.change(:mails, id, %{on: on?})
    Live.touch("pieces-mails", id)
    {:noreply, socket}
  end

  def handle_info({:row_action, "switch", %{"id" => id, "on" => on?}}, socket) do
    Samples.change(:cards, id, %{on: on?})
    Live.touch("pieces-cards", id)
    {:noreply, socket}
  end

  def handle_info({:commerce_grid, :saved, ids}, socket),
    do: {:noreply, Toast.push(socket, :success, "#{length(ids)} saved")}

  def handle_info({kind, name, what}, socket) when kind in [:row_action, :bulk_action],
    do: {:noreply, assign(socket, :heard, "#{name} #{inspect(what)}")}

  def handle_info(_message, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <.shell half="tables" user={@current_user} nonce={assigns[:csp_nonce]}>
      <div class="flex flex-wrap items-center gap-2">
        <IoButton.button what="products" />
        <AskButton.button job="commerce.sample" usable />
        <LiveSwitch.switch held={@live_held} />
        <span class="text-xs font-medium text-[#6f6d68]" data-testid="pieces-heard">{@heard}</span>
      </div>

      <.piece name="Rows, Gallery, EditGrid" for="Every list; Products in its three looks">
        <.table id="pieces-products" resource={Product} user={@current_user} look={@look}>
          <:before_table :let={table}>
            <SavedViews.row views={@saved_views} state={table.state} myself={table.myself} />
          </:before_table>
        </.table>
      </.piece>

      <.piece name="Lanes" for="Fulfilment">
        <.table id="pieces-lanes" resource={Order} user={@current_user} look={@look} />
      </.piece>

      <div class="grid grid-cols-2 gap-4 max-[980px]:grid-cols-1">
        <.piece name="MiniRows" for="Small tables in the cards of one order, product, customer">
          <Components.card title="Their orders" icon="receipt" body_class="pt-3">
            <.table
              id="pieces-mini"
              resource={Order}
              user={@current_user}
              look={@look}
              template={MiniRows}
            />
          </Components.card>
        </.piece>
        <.piece name="GroupedList" for="Emails, built-in rules, the switches of Settings">
          <.table id="pieces-mails" resource={Mail} user={@current_user} look={@look} />
        </.piece>
        <.piece name="Stream, as a feed" for="Live view">
          <.table id="pieces-events" resource={Event} user={@current_user} look={@look} />
        </.piece>
        <.piece name="Stream, as a timeline" for="What happened, on one order, product, customer">
          <Components.card title="What happened" icon="clock">
            <.table id="pieces-history" resource={History} user={@current_user} look={@look} />
          </Components.card>
        </.piece>
      </div>

      <.piece name="Gallery cards" for="Collections, Payments, Extend, Shipping, Stores">
        <.table id="pieces-cards" resource={Card} user={@current_user} look={@look} />
      </.piece>

      <.piece name="StepCards, side by side" for="Order flow">
        <.table id="pieces-steps" resource={Step} user={@current_user} look={@look} />
      </.piece>

      <.piece
        name="StepCards, one under the other"
        for="Ways to pay, a hand-made collection, the menu"
      >
        <Components.card title="Ways to pay" icon="card">
          <.table id="pieces-lines" resource={Line} user={@current_user} look={@look} />
        </Components.card>
      </.piece>

      <.piece name="Tracking" for="One shipment, One return">
        <.table id="pieces-parcel" resource={Parcel} user={@current_user} look={@look} />
      </.piece>

      <SavedViews.window views={@saved_views} user={@current_user} />
      <IoForm.window
        what="products"
        title={gettext("Import and export products")}
        current_user={@current_user}
        columns={[{"Name", "name"}, {"SKU", "sku"}, {"Price", "price"}]}
        counts={%{all: 12}}
      />
    </.shell>
    """
  end

  attr(:id, :string, required: true)
  attr(:resource, :atom, required: true)
  attr(:user, :any, required: true)
  attr(:look, :string, default: nil)
  attr(:template, :atom, default: nil)
  slot(:before_table)

  defp table(assigns) do
    ~H"""
    <.live_component
      module={Live}
      id={@id}
      resource={@resource}
      current_user={@user}
      fixed_filters={(@look && %{look: @look}) || %{}}
      template={@template}
      before_table={@before_table}
    />
    """
  end
end
