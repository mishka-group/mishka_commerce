# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Codes do
  @moduledoc ~S("Discounts": the ones used most in the last 30 days, what they brought and what they gave away.)

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Numbers.Cards
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Orders.OrderWords
  alias MishkaCommerceWeb.Parts.Overview.Frame

  @page "/admin/dashboard/commerce/discounts"

  @doc false
  @spec load(map(), map(), map()) :: map() | :failed
  def load(user, _config, _context), do: Frame.read(Cards, :codes, [user, "month"])

  @doc "Draws a line for each discount."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    assigns = assign(assigns, :page, @page)

    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="tag"
      sub={Frame.month()}
      empty={if(match?(%{rows: []}, @data), do: gettext("No order had a discount in these days."))}
      more={gettext("Discounts")}
      to={@page}
    >
      <ul class="m-0 flex list-none flex-col gap-2.5 p-0">
        <li
          :for={row <- @data.rows}
          class="mk-card relative rounded-xl border border-[#ecebe6] bg-[#faf9f6] px-3 py-2.5"
        >
          <.link
            navigate={"#{@page}/#{row.id}"}
            class="block truncate text-[12px] font-bold text-[#17161a] no-underline after:absolute after:inset-0 after:content-['']"
          >
            <bdi>{row.name || gettext("A discount that is gone")}</bdi>
          </.link>
          <dl class="m-0 mt-1.5 grid grid-cols-3 gap-2">
            <.fact label={gettext("times used")}>{Localized.number(row.uses)}</.fact>
            <.fact label={gettext("sales with it")}>{Amount.words(row.sales)}</.fact>
            <.fact label={gettext("given away")} tone={:bad}>{Amount.words(row.given)}</.fact>
          </dl>
        </li>
      </ul>
      <p class="mt-3 mb-0 border-t border-[#ecebe6] pt-3 text-[12px] font-medium text-[#6f6d68]">
        {gettext("In all {$orders} with a discount, {$amount} given away.",
          orders: OrderWords.orders(@data.orders),
          amount: Enum.map_join(@data.given, ", ", &Amount.words/1)
        )}
      </p>
    </Frame.card>
    """
  end

  attr(:label, :string, required: true)
  attr(:tone, :atom, default: nil)
  slot(:inner_block, required: true)

  defp fact(assigns) do
    ~H"""
    <div class="flex min-w-0 flex-col-reverse">
      <dt class="text-[10.5px] font-medium text-[#6f6d68]">{@label}</dt>
      <dd class={[
        "m-0 text-[13px] font-semibold [overflow-wrap:anywhere]",
        (@tone && Design.tone(@tone).fg) || "text-[#17161a]",
        Components.space_font()
      ]}>
        {render_slot(@inner_block)}
      </dd>
    </div>
    """
  end
end
