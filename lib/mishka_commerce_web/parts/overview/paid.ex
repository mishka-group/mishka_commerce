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

  @colours ~w(#4f4bcc #1f9d6b #d99a2b #c8546d #3a6fc4)

  @doc false
  @spec load(map(), map(), map()) :: [map()] | :failed
  def load(user, _config, _context), do: Frame.read(Numbers, :ways, [user, "month"])

  @doc "Draws one band of all, and a line for each."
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
      <Frame.band parts={Enum.map(@rows, &{&1.colour, &1.percent})} />
      <ul class="m-0 flex list-none flex-col gap-2.5 p-0">
        <li :for={row <- @rows} class="relative flex items-center gap-2.5 text-[12.5px]">
          <span
            aria-hidden="true"
            class="size-2.5 flex-none rounded-[3px]"
            style={"background: #{row.colour}"}
          ></span>
          <span class="min-w-0 flex-1">
            <.link
              navigate={row.navigate}
              class="block truncate font-bold text-[#17161a] no-underline after:absolute after:inset-0 after:content-[''] hover:text-[#4f4bcc]"
            >
              {row.label}
            </.link>
            <span class="block text-[11px] font-medium text-[#6f6d68]">{row.note}</span>
          </span>
          <span class={["font-semibold text-[#17161a]", Components.space_font()]}>
            {Frame.percent(row.percent)}
          </span>
        </li>
      </ul>
    </Frame.card>
    """
  end

  defp rows(ways, user) when is_list(ways) do
    all = Enum.sum_by(ways, & &1.orders)

    for {%{way: way, orders: orders, totals: totals}, index} <- Enum.with_index(ways) do
      %{
        label: OrderWords.way(way, user.site_id),
        colour: Enum.at(@colours, index, "#a6a49d"),
        percent: Numbers.percent(orders, all),
        note: Enum.map_join(totals, ", ", &Amount.words/1),
        navigate: "/admin/dashboard/commerce/orders?orders_filter_way=#{way || "none"}"
      }
    end
  end

  defp rows(_failed, _user), do: []
end
