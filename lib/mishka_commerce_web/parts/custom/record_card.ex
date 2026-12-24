# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Custom.RecordCard do
  @moduledoc """
  A record of a record type in the drawer of its type (`MishkaCommerceWeb.Templates.Gallery`), from the map of
  `MishkaCommerceWeb.Parts.Custom.TypeWords.record/2`.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Templates.Parts

  @doc "Draws the card."
  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div
      id={@id}
      class={[
        "rounded-xl border border-[#ecebe6] bg-[#faf9f6] px-3.5 py-3",
        @entry.away? && "opacity-70"
      ]}
      data-testid="commerce-fields-record"
    >
      <div class="flex flex-wrap items-center gap-2">
        <bdi class="min-w-0 flex-1 text-[13px] font-bold [overflow-wrap:anywhere] text-[#17161a]">{@entry.name}</bdi>
        <Components.pill :if={@entry.away?} entry={Design.pill(:mute, gettext("Deleted"))} />
      </div>
      <Components.facts lines>
        <:fact :for={row <- @entry.rows} label={row.name}>
          <bdi :if={row.said}>{row.said}</bdi>
          <span :if={!row.said} class="text-[#8a877f]">{gettext("No value")}</span>
        </:fact>
      </Components.facts>
      <Parts.row_buttons
        :if={@table.actions?}
        table={@table}
        record={@record}
        class="mt-2 flex-wrap justify-start min-[981px]:[&>div]:justify-start"
      />
    </div>
    """
  end
end
