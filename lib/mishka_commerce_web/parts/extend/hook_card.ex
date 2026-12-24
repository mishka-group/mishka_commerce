# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Extend.HookCard do
  @moduledoc """
  A webhook on Developers (`MishkaCommerceWeb.Templates.Gallery`), from the map of
  `MishkaCommerceWeb.Parts.Extend.HookWords.entry/2`. Its switch and its buttons are the resource's row actions.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Parts

  @doc "Draws the card."
  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div
      id={@id}
      class={[
        "rounded-xl border border-[#ecebe6] bg-[#faf9f6] px-3.5 py-[13px]",
        @entry.off? && "opacity-70"
      ]}
    >
      <div class="flex items-center gap-[11px]">
        <Components.tile icon="link" tone={:mute} size={32} />
        <span class="min-w-0 flex-1">
          <bdi
            dir="ltr"
            title={@entry.url}
            class={["block truncate text-[11.5px] text-[#17161a]", Components.mono_font()]}
          >{@entry.url}</bdi>
          <span class="block text-[11px] font-medium text-[#6f6d68]">{@entry.note}</span>
        </span>
        <Components.pill entry={@entry.pill} />
      </div>
      <div class="mt-2.5 flex flex-wrap gap-[5px]">
        <Components.chip :for={event <- @entry.events}>
          <bdi class={["text-[10.5px]", Components.mono_font()]}>{event}</bdi>
        </Components.chip>
      </div>
      <div class="mt-[11px] flex flex-wrap items-center gap-x-3.5 gap-y-2.5">
        <span class="min-w-0 flex-[1_1_200px]">
          <span class="flex items-baseline justify-between gap-2">
            <span class="text-[11px] font-bold text-[#6f6d68]">{gettext("Arrived in 30 days")}</span>
            <span class={[
              "text-[12.5px] font-semibold",
              Components.space_font(),
              if(@entry.weak?, do: "text-[#a23a52]", else: "text-[#17161a]")
            ]}>
              {@entry.shown}
            </span>
          </span>
          <Components.meter
            value={round((@entry.part || 0) * 100)}
            max={100}
            label={gettext("Arrived in 30 days")}
            shown={@entry.shown}
            tone={if @entry.weak?, do: :bad, else: :ok}
            class="mt-1 h-1.5 w-full"
          />
        </span>
        <Parts.row_buttons :if={@table.actions?} table={@table} record={@record} class="flex-wrap" />
      </div>
    </div>
    """
  end
end
