# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Orders.Index do
  @moduledoc """
  Every order of the store, `/admin/dashboard/commerce/orders` (#26).

    * **The list** is the table of `MishkaCommerce.Orders.Order` (`MishkaCommerce.Orders.Fragments.OrderTable`). Its tabs, the tiles over
      it, the counts of the ready views and the sum come from one count (`MishkaCommerce.Orders.Counts`).
    * **What a press does to many** is `MishkaCommerceWeb.Parts.Orders.OrderMoves`, up to a hundred at once.
    * **Packing slips** open as a page to print (`MishkaCommerceWeb.PackingSlipController`).
    * **New order** makes one for a buyer who did not order on the site (`MishkaCommerce.Orders.NewForm`), for who may.
      `?new=<email>` opens it for a buyer, from the page of a customer.

  A master on All stores sees the store of each row, and an order is moved in its own store. Three places take a plugin's parts:
  `commerce:orders:filters`, `commerce:orders:columns` and `commerce:orders:bulk_actions`. A bulk action is given `"ids"`, the picked
  orders its person may read.

  TODO: "Returns to answer" joins the tiles with returns (6.2). Import and Export come with files (8.1).
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.orders")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.Buyers.Helpers
  alias MishkaCommerce.Events
  alias MishkaCommerce.Orders.{NewForm, Order}
  alias MishkaCommerce.Pay.Keys
  alias MishkaCommerceWeb.{Components, PackingSlipController, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Orders.{OrderMoves, OrderTiles, OrderWords}
  alias MishkaCommerceWeb.Shared.{FormWindow, IoPage, LiveSwitch, SavedViews, StoreName}
  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Table.Web.UrlSync
  alias MishkaGervaz.Toast

  @table "commerce-orders-table"
  @new "commerce-order-new"

  @impl true
  def mount(params, _session, %{assigns: %{current_user: user}} = socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Orders"),
        site_name: StoreName.of(user.site_id),
        ids: %{table: @table, new: @new},
        makes?: OrderMoves.may?(user, :order_place),
        defaults: %{site_id: user.site_id}
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> IoPage.attach("orders")
      |> SavedViews.attach(page: "orders", all: gettext("Every order"), ready: ready())
      |> LiveSwitch.tables("orders", & &1)
      |> Toast.attach()
      |> for_buyer(params)

    {:ok, new_socket}
  end

  defp for_buyer(%{assigns: %{makes?: true}} = socket, %{"new" => email}) when is_binary(email) do
    new_socket = assign(socket, :defaults, Map.put(socket.assigns.defaults, :email, email))
    if connected?(socket), do: FormWindow.show(new_socket, @new), else: new_socket
  end

  defp for_buyer(socket, _params), do: socket

  defp ready,
    do: Enum.reject(views(), &(&1.counted == "cod_on_its_way" and not Keys.by_hand?("offline")))

  defp views do
    [
      %{
        name: gettext("To ship, placed today"),
        note: gettext("Paid today and not packed yet."),
        filters: %{"lane" => "to_ship", "period" => "today"},
        counted: "to_ship_today"
      },
      %{
        name: gettext("On hold this week"),
        note: gettext("Placed in the last seven days. Release them or cancel them."),
        filters: %{"lane" => "on_hold", "period" => "week"},
        counted: "on_hold_week"
      },
      %{
        name: gettext("Cash on delivery, on its way"),
        note: gettext("The courier brings the money."),
        filters: %{"lane" => "on_its_way", "way" => "offline:cash_on_delivery"},
        counted: "cod_on_its_way"
      },
      %{
        name: gettext("Risk to look at"),
        note: gettext("The provider finds the payment risky, and nobody answered yet."),
        filters: %{"mark" => "risk"},
        counted: "risk"
      },
      %{
        name: gettext("Pickup at the shop"),
        note: gettext("The buyer comes for it."),
        filters: %{"mark" => "pickup"},
        counted: "pickup"
      },
      %{
        name: gettext("Test orders"),
        note: gettext("Made with test keys. No total counts them."),
        filters: %{"mark" => "test"},
        counted: "tests"
      }
    ]
  end

  @impl true
  def handle_params(params, uri, socket),
    do: {:noreply, assign(socket, :url_state, UrlSync.decode(params, uri, Order))}

  @impl true
  def handle_event("commerce_bulk_part", %{"key" => key} = picked, socket) do
    case OrderMoves.picked_ids(picked, socket.assigns.current_user) do
      :too_many ->
        {:noreply, Toast.push(socket, :warn, OrderMoves.too_many())}

      ids ->
        params = %{"ids" => ids}
        {:noreply, Slots.handle(Events.orders_bulk_actions(), key, socket, params)}
    end
  end

  def handle_event(_another, _params, socket), do: {:noreply, socket}

  @impl true
  def handle_info({:orders_picked, _move, :too_many}, socket),
    do: {:noreply, Toast.push(socket, :warn, OrderMoves.too_many())}

  def handle_info({:orders_picked, :pack, ids}, socket) do
    new_socket = OrderMoves.pack(socket, ids)
    Table.touch(@table, ids)
    {:noreply, new_socket}
  end

  def handle_info({:orders_picked, :slips, ids}, socket),
    do: {:noreply, redirect(socket, to: PackingSlipController.path(ids))}

  def handle_info({:toast_undo, {:orders_unpack, ids}}, socket) do
    new_socket = OrderMoves.unpack(socket, ids)
    Table.touch(@table, ids)
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :create, %NewForm{} = form}, socket),
    do: {:noreply, made(socket, form)}

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp made(socket, %{wants_link: true, order_id: id}),
    do: push_navigate(socket, to: OrderWords.path(id) <> "?pay=link")

  defp made(socket, %{order_id: id, trouble: "" <> trouble} = form) do
    words = gettext("{$made} But: {$trouble}", made: made_words(form), trouble: trouble)
    Toast.push(socket, :warn, words, opens(id) ++ [ms: 12_000])
  end

  defp made(socket, %{order_id: id} = form),
    do: Toast.push(socket, :ok, made_words(form), opens(id))

  defp opens(id), do: [navigate: OrderWords.path(id), link_label: gettext("Open it")]

  defp made_words(%{email: email, number: number, site_id: site_id}) when email in [nil, ""],
    do:
      gettext("In {$store}, the order {$number} is created.",
        number: number,
        store: StoreName.of(site_id)
      )

  defp made_words(%{email: email, number: number, site_id: site_id}) do
    gettext("In {$store}, the order {$number} for {$email} is created.",
      number: number,
      email: Helpers.readable(email),
      store: StoreName.of(site_id)
    )
  end

  ## The words of the page

  defp views(views, state) do
    counts = OrderTiles.counts(state) || %{}

    ready =
      for view <- views.ready,
          count = counts[view.counted],
          count == nil or count > 0,
          do: Map.put(view, :count, count)

    %{views | ready: ready}
  end

  defp mark_words("test", _site_id) do
    gettext(
      "Only test orders, made with test keys. They hold no stock, take no money and are in no report."
    )
  end

  defp mark_words("step:" <> key, site_id) do
    case List.keyfind(OrderWords.steps(site_id), key, 1) do
      {label, _key} -> gettext("Only orders that wait at the step {$step}.", step: label)
      nil -> gettext("Only orders that wait at one step.")
    end
  end

  defp mark_words("pickup", _site_id), do: gettext("Only orders the buyer picks up.")

  defp mark_words(_risk, _site_id) do
    gettext(
      "Only orders whose payment the provider finds risky. Open one, look at the buyer and the address, and answer there."
    )
  end

  defp sum(state), do: OrderTiles.sum(state, Shared.table_counts(state).total)
end
