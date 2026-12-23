# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Extend.PluginLine do
  @moduledoc """
  A plugin on Extend (`MishkaCommerceWeb.Templates.Gallery`), from the map of `MishkaCommerceWeb.Parts.Extend.PluginWords.entry/2`:
  its own mark and name, what it does and adds, and its switches, which are the resource's row action.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Parts

  @doc "The names over the columns."
  @spec head(map()) :: Phoenix.LiveView.Rendered.t()
  attr(:switches, :string, required: true)

  def head(assigns) do
    ~H"""
    <div class="grid grid-cols-[minmax(0,1fr)_minmax(0,1.75fr)_190px] gap-4 border-y border-[#ecebe6] bg-[#faf9f6] px-5 py-2 text-[11px] font-bold text-[#6f6d68] max-[980px]:hidden">
      <span>{gettext("Plugin")}</span>
      <span>{gettext("What it does and what it adds")}</span>
      <span class="text-end">{@switches}</span>
    </div>
    """
  end

  @doc "Draws the line."
  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div
      id={@id}
      class="grid grid-cols-[minmax(0,1fr)_minmax(0,1.75fr)_190px] items-start gap-4 border-b border-[#f0efea] px-5 py-3.5 max-[980px]:grid-cols-1 max-[980px]:gap-2.5"
    >
      <span class="flex min-w-0 items-start gap-[11px]">
        <Components.tile icon="puzzle" mark={@entry.mark} size={38} />
        <span class="min-w-0">
          <span class="flex flex-wrap items-baseline gap-x-2 gap-y-1">
            <span class="text-[13.5px] font-bold text-[#17161a]">{@entry.name}</span>
            <bdi
              :if={@entry.version}
              class={["text-[10.5px] text-[#6f6d68]", Components.mono_font()]}
            >{@entry.version}</bdi>
          </span>
          <span class="mt-[5px] flex flex-wrap items-center gap-1.5">
            <Components.pill entry={@entry.pill} />
            <bdi :if={@entry.by} class="text-[11px] font-medium text-[#6f6d68]">{@entry.by}</bdi>
          </span>
        </span>
      </span>
      <span class="min-w-0">
        <span class="block text-[12.5px] font-medium text-[#3a382f]">{@entry.summary}</span>
        <span class="mt-2 flex flex-wrap gap-1.5">
          <Components.chip :for={chip <- @entry.chips} class="max-w-full">
            <span class="truncate" title={chip.tip}>
              <span class="me-1.5 font-extrabold text-[#4f4bcc]">{chip.kind}</span>{chip.name}
            </span>
          </Components.chip>
          <Components.chip :if={@entry.more > 0}>
            {gettext("{$count} more", count: @entry.more)}
          </Components.chip>
        </span>
        <span
          :if={@entry.note}
          class="mt-2 flex items-start gap-[5px] text-[11.5px] font-semibold text-[#6f6d68]"
        >
          <Components.glyph name="lock" size={12} class="mt-0.5 flex-none" />{@entry.note}
        </span>
      </span>
      <Parts.row_buttons
        :if={@table.actions?}
        table={@table}
        record={@record}
        class="w-full [&>div]:w-full"
      />
    </div>
    """
  end
end
