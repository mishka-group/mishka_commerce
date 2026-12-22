# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Cards.PluginCard do
  @moduledoc """
  A plugin on Extend (`MishkaCommerceWeb.Templates.Gallery`):

      %{name: "Loyalty points", icon: "gift", tone: :warn, state: :on, about: "Points for every order…",
        by: "Mishka Group", version: "1.2.0", chips: ["Orders", "Customers"], locked: nil}

  `chips` are the places it joins. `locked` says why it cannot be turned off, when it cannot. Its switch and
  its other buttons are the resource's row actions.
  """

  use Phoenix.Component

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Parts

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div id={@id} class="flex h-full flex-col gap-2.5 p-4">
      <div class="flex items-start gap-3">
        <Components.tile icon={@entry[:icon] || "puzzle"} tone={@entry[:tone] || :info} size={36} />
        <div class="min-w-0 flex-1">
          <div class="flex flex-wrap items-center gap-2">
            <span class="text-[13.5px] font-bold text-[#17161a]">{@entry.name}</span>
            <Components.state_pill :if={@entry[:state]} kind={:plugin} state={@entry.state} />
          </div>
          <div class="mt-0.5 text-[11px] font-medium text-[#6f6d68]">
            {@entry[:by]}
            <bdi :if={@entry[:version]} class={Components.mono_font()}>{@entry.version}</bdi>
          </div>
        </div>
      </div>
      <p :if={@entry[:about]} class="m-0 line-clamp-3 text-xs font-medium text-[#5c5a54]">
        {@entry.about}
      </p>
      <div :if={@entry[:chips]} class="flex flex-wrap gap-1.5">
        <Components.chip :for={chip <- @entry.chips}>{chip}</Components.chip>
      </div>
      <p
        :if={@entry[:locked]}
        class="m-0 flex items-center gap-1.5 text-[11px] font-semibold text-[#6f6d68]"
      >
        <Components.glyph name="lock" size={12} />{@entry.locked}
      </p>
      <Parts.row_buttons
        :if={@table.actions?}
        table={@table}
        record={@record}
        class="mt-auto flex-wrap"
      />
    </div>
    """
  end
end
