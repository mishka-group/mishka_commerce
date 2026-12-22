# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Cards.StoreCard do
  @moduledoc """
  One store, for a master on Stores (`MishkaCommerceWeb.Templates.Gallery`, `columns: 1`):

      %{name: "Kiln & Co.", swatch: "#fbf0e3", state: :open, chips: ["Main store"], host: "kiln.shop",
        about: "Ceramics", currency: "USD",
        facts: [%{label: "Sales this week", value: "$12,840", share: 72, note: "up 8%"}]}

  A fact with a `share` (0 to 100) gets a bar.
  """

  use Phoenix.Component

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Parts

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div class="flex flex-wrap items-center gap-3 px-5 pt-4">
      <Components.swatch swatch={@entry[:swatch]} icon="store" size={42} />
      <div class="min-w-0 flex-1 basis-48">
        <div class="flex flex-wrap items-center gap-2">
          <span class={["text-[15.5px] font-semibold text-[#17161a]", Components.space_font()]}>
            <bdi>{@entry.name}</bdi>
          </span>
          <Components.state_pill :if={@entry[:state]} kind={:store} state={@entry.state} />
          <Components.chip :for={chip <- @entry[:chips] || []}>{chip}</Components.chip>
        </div>
        <div class="mt-0.5 truncate text-[11.5px] font-medium text-[#6f6d68]">
          <bdi class={Components.mono_font()}>{@entry[:host]}</bdi>
          <span :for={word <- Enum.filter([@entry[:about], @entry[:currency]], & &1)}>
            <span aria-hidden="true">·</span> {word}
          </span>
        </div>
      </div>
      <Parts.row_buttons :if={@table.actions?} table={@table} record={@record} />
    </div>
    <dl class="m-0 grid grid-cols-[repeat(auto-fit,minmax(118px,1fr))] gap-3 px-5 pt-3.5 pb-4">
      <div :for={fact <- @entry[:facts] || []} class="min-w-0">
        <dt class="truncate text-[10.5px] font-bold text-[#6f6d68]">{fact.label}</dt>
        <dd class="m-0 mt-0.5 text-[13px] font-bold text-[#17161a]">
          {fact.value}
          <span :if={fact[:note]} class="block truncate text-[11px] font-medium text-[#6f6d68]">
            {fact.note}
          </span>
          <Components.meter
            :if={fact[:share]}
            value={fact.share}
            max={100}
            label={fact.label}
            shown={fact.value}
            class="mt-1.5 h-1.5 w-full"
          />
        </dd>
      </div>
    </dl>
    """
  end
end
