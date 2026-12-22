# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.PlaceCard do
  @moduledoc "One pickup place (`MishkaCommerce.Delivery.Fragments.PickupList` in `MishkaCommerceWeb.Templates.Gallery`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Delivery.Rates
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Parts

  @spec entry(map(), map()) :: map()
  def entry(%{name: name, address: address, hours: hours, ready_in: ready}, _state),
    do: %{name: name, address: address, hours: hours, ready: Rates.ready(ready)}

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div
      id={@id}
      class="flex items-start gap-2.5 rounded-xl border border-[#ecebe6] bg-[#faf9f6] px-3 py-2.5"
    >
      <Components.tile icon="store" tone={:mute} size={30} />
      <div class="min-w-0 flex-1">
        <div class="text-[12.5px] font-bold [overflow-wrap:anywhere] text-[#17161a]">
          <bdi>{@entry.name}</bdi>
        </div>
        <div class="text-[11px] font-medium [overflow-wrap:anywhere] whitespace-pre-line text-[#6f6d68]">
          <bdi>{@entry.address}</bdi>
        </div>
        <div class="text-[11px] font-medium [overflow-wrap:anywhere] text-[#6f6d68]">
          <bdi>{@entry.hours}</bdi> · {@entry.ready}
        </div>
      </div>
      <Parts.row_buttons
        :if={@table.actions?}
        table={@table}
        record={@record}
        class="ms-auto flex-none justify-end [&_.lbl]:sr-only [&_button]:size-[30px] [&_button]:justify-center [&_button]:p-0 max-[640px]:[&_button]:size-11"
      />
    </div>
    """
  end

  @spec more() :: String.t()
  def more, do: gettext("Show more places")

  @spec empty() :: String.t()
  def empty, do: gettext("Add the place where buyers come for their order.")
end
