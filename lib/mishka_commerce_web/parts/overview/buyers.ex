# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Buyers do
  @moduledoc ~S("Buyers": how many of those who bought in the last 30 days had bought before, and who spent the most.)

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Numbers
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Orders.OrderWords
  alias MishkaCommerceWeb.Parts.Overview.Frame

  @customers "/admin/dashboard/commerce/customers"

  @doc false
  @spec load(map(), map(), map()) :: map() | :failed
  def load(user, _config, _context), do: Frame.read(Numbers, :buyers, [user, "month"])

  @doc "Draws the share that came back, and the best."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    assigns = assign(assigns, customers: @customers, again: again(assigns.data))

    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="users"
      sub={Frame.month()}
      empty={if(match?(%{all: 0}, @data), do: gettext("Nobody bought yet."))}
      more={gettext("Customers")}
      to={@customers}
    >
      <div class="flex items-center gap-4">
        <span
          role="meter"
          aria-label={gettext("Buyers who had bought before")}
          aria-valuemin="0"
          aria-valuemax="100"
          aria-valuenow={@again}
          aria-valuetext={
            gettext("{$again} of {$buyers}",
              again: @data.again,
              buyers: @data.buyers
            )
          }
          class="relative grid size-[88px] flex-none place-items-center rounded-full"
          style={"background: conic-gradient(#4f4bcc #{@again}%, #dcdaf7 0)"}
        >
          <span class="grid size-[62px] place-content-center rounded-full bg-white text-center">
            <span class={["text-[15px] font-semibold text-[#17161a]", Components.space_font()]}>
              {Frame.percent(@again)}
            </span>
            <span class="text-[10px] font-medium text-[#6f6d68]">{gettext("came back")}</span>
          </span>
        </span>
        <div class="min-w-0 flex-1">
          <Components.facts lines>
            <:fact label={gettext("Bought in these days")}>{Localized.number(@data.buyers)}</:fact>
            <:fact label={gettext("New customers")}>{Localized.number(@data.new)}</:fact>
            <:fact label={gettext("Customers in all")}>{Localized.number(@data.all)}</:fact>
          </Components.facts>
        </div>
      </div>
      <h3 :if={@data.best != []} class="mt-3 mb-0 text-[12px] font-bold text-[#6f6d68]">
        {gettext("Best buyers")}
      </h3>
      <ul :if={@data.best != []} class="m-0 mt-3 flex list-none flex-col gap-2.5 p-0">
        <li :for={buyer <- @data.best} class="relative flex items-center gap-2.5">
          <Components.avatar name={name(buyer)} size={28} />
          <span class="min-w-0 flex-1">
            <.link
              navigate={"#{@customers}/#{buyer.id}"}
              class="block truncate text-[12.5px] font-bold text-[#17161a] no-underline after:absolute after:inset-0 after:content-[''] hover:text-[#4f4bcc]"
            >
              <bdi>{name(buyer)}</bdi>
            </.link>
            <span class="block text-[11px] font-medium text-[#6f6d68]">
              {OrderWords.orders(buyer.orders)}
            </span>
          </span>
          <Components.money money={buyer.spent} />
        </li>
      </ul>
    </Frame.card>
    """
  end

  defp again(%{again: again, buyers: buyers}), do: Numbers.percent(again, buyers)
  defp again(_failed), do: 0

  defp name(%{name: name, email: email}),
    do: OrderWords.buyer(%{customer_name: name, email: email})
end
