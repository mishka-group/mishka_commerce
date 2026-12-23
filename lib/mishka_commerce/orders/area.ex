# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Area do
  @moduledoc """
  The orders area: orders, their lines, their history and the steps they go through.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Orders
  alias MishkaCommerce.Orders.Placing
  alias MishkaCommerceWeb.Live.Admin.Dashboard.Flow

  @impl true
  def placing, do: [Placing]

  @impl true
  def samples, do: [Orders.Samples]

  @impl true
  def routes(:admin), do: [{:live, "/commerce/flow", Flow.Index, :index}]
  def routes(_type), do: []

  @impl true
  def menu do
    [
      %{
        key: "commerce.flow",
        label: gettext_noop("Order flow"),
        path: "/admin/dashboard/commerce/flow",
        module: Flow.Index,
        parent: "commerce",
        order: 140,
        permissions: ["admin:dashboard:commerce:extend"]
      }
    ]
  end
end
