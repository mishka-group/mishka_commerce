# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Paid do
  @moduledoc ~S("How buyers paid": the share of each way to pay among the orders sold in the last 30 days, and what they came to.)

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Amount, Numbers}
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Orders.OrderWords
  alias MishkaCommerceWeb.Parts.Overview.Frame

  @doc false
  @spec load(map(), map(), map()) :: [map()] | :failed
  def load(user, _config, _context), do: Frame.read(Numbers, :ways, [user, "month"])

  @doc "Draws a bar for each way."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    assigns = assign(assigns, :rows, rows(assigns.data, assigns.current_user))

    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="card"
      sub={Frame.month()}
      empty={if(@rows == [], do: gettext("No order was paid in these days."))}
      more={gettext("Payments")}
      to="/admin/dashboard/commerce/payments"
    >
      <Components.bars rows={@rows} />
    </Frame.card>
    """
  end

  defp rows(ways, user) when is_list(ways) do
    all = Enum.sum_by(ways, & &1.orders)

    for %{way: way, orders: orders, totals: totals} <- ways do
      %{
        label: OrderWords.way(way, user.site_id),
        value: orders,
        shown: orders |> Numbers.percent(all) |> Frame.percent(),
        note: Enum.map_join(totals, ", ", &Amount.words/1),
        navigate: "/admin/dashboard/commerce/orders?orders_filter_way=#{way || "none"}"
      }
    end
  end

  defp rows(_failed, _user), do: []
end
