# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Latest do
  @moduledoc ~S("Orders as they come in": the six that came last, each a link to its page.)

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Numbers.Cards
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Orders.{OrderRow, OrderWords}
  alias MishkaCommerceWeb.Parts.Overview.Frame
  alias MishkaCommerceWeb.Shared.StoreName

  @doc false
  @spec load(map(), map(), map()) :: [struct()] | :failed
  def load(user, _config, _context), do: Frame.read(Cards, :latest, [user])

  @doc "Draws a line for each order."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    assigns = assign(assigns, :all?, is_nil(assigns.current_user.site_id))

    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="inbox"
      sub={gettext("The latest ones, without the tests.")}
      empty={if(@data == [], do: gettext("No order came yet."))}
      more={gettext("All orders")}
      to="/admin/dashboard/commerce/orders"
    >
      <ul class="m-0 flex list-none flex-col p-0">
        <li
          :for={order <- @data}
          id={"commerce-overview-order-#{order.id}"}
          class="mk-row mk-in relative flex flex-wrap items-center gap-x-4 gap-y-1.5 border-t border-[#f2f1ec] py-2.5 first:border-t-0"
          data-testid="commerce-overview-order"
        >
          <span class="flex min-w-0 flex-[1_1_180px] items-center gap-2.5">
            <Components.avatar name={OrderWords.buyer(order)} size={32} />
            <span class="min-w-0">
              <.link
                navigate={OrderWords.path(order)}
                class="block truncate text-[12.5px] font-bold text-[#17161a] no-underline after:absolute after:inset-0 after:content-['']"
              >
                <bdi>{OrderWords.buyer(order)}</bdi>
              </.link>
              <span class="block truncate text-[11px] font-medium text-[#6f6d68]">
                <bdi class={Components.mono_font()}>{order.number}</bdi>
                · {Localized.ago(order.placed_at)}
                <span :if={@all?}>· <bdi>{StoreName.of(order.site_id)}</bdi></span>
              </span>
            </span>
          </span>
          <span class="min-w-0 flex-[1_1_200px] max-[640px]:hidden">{OrderRow.items(order, %{})}</span>
          <span class="flex-none text-end">
            <Components.money money={order.total} />
            <span class="block text-[11px] font-medium text-[#6f6d68]">
              {OrderWords.payment(order).label}
            </span>
          </span>
          <span class="flex-none"><Components.pill entry={OrderWords.delivery(order)} /></span>
        </li>
      </ul>
    </Frame.card>
    """
  end
end
