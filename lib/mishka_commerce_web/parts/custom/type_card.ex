# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Custom.TypeCard do
  @moduledoc """
  A record type on the page Custom fields (`MishkaCommerceWeb.Templates.Gallery`), from the map of
  `MishkaCommerceWeb.Parts.Custom.TypeWords.entry/2`. Its buttons are the resource's row actions.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Parts

  @doc "Draws the card."
  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div id={@id} class="flex min-w-0 flex-col rounded-xl border border-[#ecebe6] bg-white p-3.5">
      <div class="flex items-start gap-2.5">
        <Components.tile icon="layers" tone={:info} size={34} />
        <span class="min-w-0 flex-1">
          <span class="flex flex-wrap items-center gap-1.5">
            <bdi class="text-[13px] font-bold [overflow-wrap:anywhere] text-[#17161a]">{@entry.name}</bdi>
            <span
              :if={@entry.new?}
              class="rounded-md border border-[#cfe9dc] bg-[#e9f6ef] px-1.5 py-px text-[10px] font-bold text-[#177a53]"
            >
              {gettext("New")}
            </span>
          </span>
          <bdi
            dir="ltr"
            class={[
              "mt-0.5 block text-[11px] [overflow-wrap:anywhere] text-[#6f6d68]",
              Components.mono_font()
            ]}
          >{@entry.key}</bdi>
        </span>
      </div>
      <div class="mt-2.5 text-[11px] font-bold text-[#6f6d68]">{gettext("Its fields")}</div>
      <div class="mt-[5px] flex flex-wrap gap-[5px]">
        <Components.chip :for={field <- @entry.fields}>{field}</Components.chip>
      </div>
      <div class="mt-2.5 text-[11px] font-bold text-[#6f6d68]">{gettext("Picked on")}</div>
      <div class="mt-[5px] flex flex-wrap items-center gap-[5px]">
        <Components.chip :for={record <- @entry.picked_on}>{record}</Components.chip>
        <span class="text-[11px] font-medium text-[#6f6d68]">{@entry.said}</span>
      </div>
      <Components.meter
        value={@entry.picked}
        max={max(@entry.of, 1)}
        label={gettext("Picked on")}
        shown={@entry.said}
        class="mt-2 h-1 w-full"
      />
      <Parts.row_buttons
        :if={@table.actions?}
        table={@table}
        record={@record}
        class="mt-3 flex-wrap justify-start min-[981px]:[&>div]:justify-start"
      />
    </div>
    """
  end
end
