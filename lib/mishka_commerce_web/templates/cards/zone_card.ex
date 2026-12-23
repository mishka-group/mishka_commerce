# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Cards.ZoneCard do
  @moduledoc """
  A shipping zone with its rates, one a line (`MishkaCommerceWeb.Templates.Gallery`, `columns: 1`):

      %{name: "Europe", look: zone.look, places: "4 countries · Germany, France and 2 more", count: "3 rates", note: "2 offered", on?: true,
        blocked?: false,
        rates: [%{id: rate.id, name: "Standard", days: "3 to 5 days", price: "$6.00, free from $80.00", on?: true,
                  pill: Design.pill(:ok, "Offered"), switch: "Stop offering Standard", edit: "Change Standard"}]}

  A press on a rate's buttons reaches the page as `"rate_withhold"` or `"rate_offer"` with its `id`, and opens the form
  `commerce-shipping-rate-edit`. A zone in which nobody can finish the checkout says so, with `"zone_add_rate"` as the way out.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Shared.FormWindow
  alias MishkaCommerceWeb.Templates.Parts

  @edit "commerce-shipping-rate-edit"

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    assigns = Map.put(assigns, :window, @edit)

    ~H"""
    <div id={@id} class="overflow-hidden rounded-[14px] border border-[#ecebe6] bg-[#faf9f6]">
      <div class="mk-row flex items-center gap-3 border-b border-[#f0efea] bg-white px-3.5 py-3">
        <Components.swatch look={@entry.look} size={38} class={!@entry.on? && "opacity-60"} />
        <div class="min-w-0 flex-1">
          <div class="flex flex-wrap items-center gap-2">
            <span class="text-[13.5px] font-bold [overflow-wrap:anywhere] text-[#17161a]"><bdi>{@entry.name}</bdi></span>
            <Components.pill :if={!@entry.on?} entry={Design.pill(:mute, gettext("Paused"))} />
          </div>
          <div class="mt-0.5 truncate text-[11.5px] font-medium text-[#6f6d68]">{@entry.places}</div>
        </div>
        <div class="text-end text-[11px] font-medium text-[#6f6d68]">
          <div class="text-xs font-bold text-[#17161a]">{@entry.count}</div>
          <div>{@entry.note}</div>
        </div>
        <Components.glyph
          name="chevr"
          size={15}
          stroke="2"
          class="flex-none text-[#a8a5a0] rtl:-scale-x-100"
        />
        <Parts.row_buttons :if={@table.actions?} table={@table} record={@record} />
      </div>
      <ul :if={@entry.rates != []} class="m-0 list-none p-0">
        <li
          :for={rate <- @entry.rates}
          class="grid grid-cols-[minmax(0,1.3fr)_minmax(0,1.5fr)_96px_74px] items-center gap-3 border-b border-[#f0efea] px-3.5 py-[9px] last:border-b-0 max-[640px]:grid-cols-[minmax(0,1fr)_auto] max-[640px]:gap-y-1.5"
          data-testid={"commerce-shipping-rate-#{rate.id}"}
        >
          <span class={["min-w-0", !rate.on? && "opacity-70"]}>
            <span class="block text-[12.5px] font-bold [overflow-wrap:anywhere] text-[#17161a]"><bdi>{rate.name}</bdi></span>
            <span class="block text-[11px] font-medium text-[#6f6d68]"><bdi>{rate.days}</bdi></span>
          </span>
          <span class="text-xs font-semibold text-[#3a382f] max-[640px]:order-last max-[640px]:col-span-2">
            {rate.price}
          </span>
          <span class="max-[640px]:hidden"><Components.pill entry={rate.pill} /></span>
          <span class="relative z-[1] flex justify-end gap-1.5">
            <Components.action_button
              variant={:icon}
              icon={(rate.on? && "pause") || "play"}
              label={rate.switch}
              phx-click={(rate.on? && "rate_withhold") || "rate_offer"}
              phx-value-id={rate.id}
              id={"#{@id}-switch-#{rate.id}"}
              data-testid={"commerce-shipping-rate-switch-#{rate.id}"}
            />
            <Components.action_button
              variant={:icon}
              icon="edit"
              label={rate.edit}
              phx-click={FormWindow.open(@window, record_id: rate.id)}
              aria-haspopup="dialog"
              id={"#{@id}-edit-#{rate.id}"}
              data-testid={"commerce-shipping-rate-edit-#{rate.id}"}
            />
          </span>
        </li>
      </ul>
      <div
        :if={@entry.blocked?}
        class="flex flex-wrap items-center gap-2.5 bg-[#fdf3dc] px-3.5 py-2.5 text-xs font-semibold text-[#8a5a00]"
        role="status"
      >
        <Components.glyph name="warn" size={14} />
        <span class="min-w-0 flex-1">
          {gettext("No rate is offered here, so a buyer in this zone cannot finish the checkout.")}
        </span>
        <span class="relative z-[1]">
          <Components.action_button
            variant={:small}
            phx-click="zone_add_rate"
            phx-value-id={@record.id}
            data-testid={"commerce-shipping-zone-add-rate-#{@record.id}"}
          >
            {gettext("Add a rate")}
          </Components.action_button>
        </span>
      </div>
    </div>
    """
  end
end
