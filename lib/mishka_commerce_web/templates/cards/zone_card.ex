# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Cards.ZoneCard do
  @moduledoc """
  A shipping zone with its rates, one a line (`MishkaCommerceWeb.Templates.Gallery`, `columns: 1`):

      %{name: "Europe", places: "27 countries", share: "41% of orders", days: "2 to 5 days", on?: true,
        store: "Kiln & Co.",
        rates: [%{name: "Standard", rule: "Up to 2 kg", price: %Money{}, days: "3–5 days"}]}

  A zone with no rate says so, since nobody there can order.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Templates.Parts

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div id={@id} class="flex flex-wrap items-center gap-3 px-5 py-3.5">
      <Components.tile icon="globe" tone={(@entry[:on?] == false && :mute) || :blue} size={38} />
      <div class="min-w-0 flex-1 basis-40">
        <div class="flex flex-wrap items-center gap-2">
          <span class="text-[13.5px] font-bold text-[#17161a]">{@entry.name}</span>
          <Components.pill
            :if={@entry[:on?] == false}
            entry={Design.pill(:mute, gettext("Paused"))}
          />
        </div>
        <div class="mt-0.5 truncate text-[11.5px] font-medium text-[#6f6d68]">{@entry[:places]}</div>
        <Components.store_label :if={@entry[:store]} name={@entry.store} class="mt-0.5" />
      </div>
      <div class="text-end text-[11.5px] font-medium text-[#6f6d68]">
        <div :if={@entry[:share]} class="font-bold text-[#17161a]">{@entry.share}</div>
        <div :if={@entry[:days]}>{@entry.days}</div>
      </div>
      <Parts.row_buttons :if={@table.actions?} table={@table} record={@record} />
    </div>
    <div
      :if={@entry.rates == []}
      class="mx-5 mb-4 flex items-center gap-2 rounded-xl border border-[#f0dfb8] bg-[#fdf3dc] px-3.5 py-2.5 text-xs font-semibold text-[#8a5a00]"
      role="status"
    >
      <Components.glyph name="warn" size={14} />
      {gettext("No rate yet, so nobody here can order.")}
    </div>
    <ul :if={@entry.rates != []} class="m-0 list-none border-t border-[#f0efea] p-0">
      <li
        :for={rate <- @entry.rates}
        class="grid grid-cols-[1.3fr_1.5fr_96px_74px] items-center gap-3 border-b border-[#f0efea] py-2.5 ps-[70px] pe-5 text-xs last:border-b-0 max-[640px]:grid-cols-2 max-[640px]:ps-5"
      >
        <span class="truncate font-bold text-[#17161a]">{rate.name}</span>
        <span class="truncate font-medium text-[#6f6d68] max-[640px]:text-end">{rate[:rule]}</span>
        <Components.money money={rate[:price]} class="text-end max-[640px]:text-start" />
        <span class="text-end font-medium text-[#6f6d68]">{rate[:days]}</span>
      </li>
    </ul>
    """
  end
end
