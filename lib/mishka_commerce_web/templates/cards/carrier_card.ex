# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Cards.CarrierCard do
  @moduledoc """
  A courier (`MishkaCommerceWeb.Templates.Gallery`):

      %{name: "DHL Express", note: "38 parcels on their way", on_time: "96%", tone: :ok,
        pill: Design.pill(:ok, "Connected"), store: "Kiln & Co."}

  `on_time` is the share of parcels that came when they should, in `tone`.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Templates.Parts

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div
      id={@id}
      class="flex items-center gap-3 rounded-xl border border-[#ecebe6] bg-[#faf9f6] px-3.5 py-3"
    >
      <Components.tile icon="truck" tone={:blue} size={32} />
      <div class="min-w-0 flex-1">
        <div class="truncate text-[12.5px] font-bold text-[#17161a]">{@entry.name}</div>
        <div :if={@entry[:note]} class="text-[11px] font-medium text-[#6f6d68]">
          {@entry.note}
        </div>
        <Components.store_label :if={@entry[:store]} name={@entry.store} />
      </div>
      <div :if={@entry[:on_time]} class="text-end">
        <div class={["text-[13px] font-bold", Design.tone(@entry[:tone] || :ok).fg]}>
          {@entry.on_time}
        </div>
        <div class="text-[10.5px] font-medium text-[#6f6d68]">{gettext("on time")}</div>
      </div>
      <Components.pill :if={@entry[:pill]} entry={@entry.pill} />
      <Parts.row_buttons :if={@table.actions?} table={@table} record={@record} />
    </div>
    """
  end
end
