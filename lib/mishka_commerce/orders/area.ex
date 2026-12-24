# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Area do
  @moduledoc """
  The orders area: orders, their lines, their history and the steps they go through.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Orders, Returns, Settings}
  alias MishkaCommerce.Orders.Placing
  alias MishkaCommerceWeb.Live.Admin.Dashboard.{Flow, Order}
  alias MishkaCommerceWeb.Live.Admin.Dashboard.Orders, as: OrdersPage
  alias MishkaCommerceWeb.PackingSlipController

  @names ["admin:dashboard:commerce:order"]

  @impl true
  def plugins, do: [Orders.Hooks.Needs]

  @impl true
  def placing, do: [Placing]

  @impl true
  def samples, do: [Orders.Samples, Returns.Samples]

  @impl true
  def settings do
    [
      Settings.define("commerce.orders.unpaid_days", :integer,
        default: 3,
        min: 1,
        max: 14,
        unit: gettext_noop("days"),
        group: "orders",
        label: gettext_noop("Cancel an unpaid order after"),
        description:
          gettext_noop(
            "For a bank transfer, a failed payment and an order paid at pickup. Its stock is for sale again."
          )
      ),
      Settings.define("commerce.orders.hold_risky", :boolean,
        default: true,
        group: "orders",
        label: gettext_noop("Hold an order whose payment looks very risky"),
        description:
          gettext_noop("It waits until somebody looked at it. Before that it is not packed.")
      )
    ]
  end

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce/orders", OrdersPage.Index, :index},
      {:get, "/commerce/orders/slips", PackingSlipController, :show, private: %{accepts: :any}},
      {:live, "/commerce/orders/:id", Order.Index, :index},
      {:live, "/commerce/flow", Flow.Index, :index}
    ]
  end

  def routes(_type), do: []

  @impl true
  def menu do
    [
      %{
        key: "commerce.orders",
        label: gettext_noop("Orders"),
        path: "/admin/dashboard/commerce/orders",
        module: OrdersPage.Index,
        parent: "commerce",
        order: 20,
        permissions: @names
      },
      %{
        key: "commerce.order",
        label: gettext_noop("One order"),
        path: "/admin/dashboard/commerce/orders/:id",
        module: Order.Index,
        parent: "commerce",
        nav: false,
        mark: "commerce.orders",
        permissions: @names
      },
      %{
        key: "commerce.flow",
        label: gettext_noop("Order flow"),
        path: "/admin/dashboard/commerce/flow",
        module: Flow.Index,
        parent: "commerce.extend",
        order: 10,
        permissions: ["admin:dashboard:commerce:extend"]
      }
    ]
  end
end
