# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.RuleRow do
  @moduledoc """
  One rule of the store (`MishkaCommerce.Store.Rule` in `MishkaCommerceWeb.Templates.Gallery`): what it does in plain
  words, with its switch, or its number and the button that changes it.
  """

  use Phoenix.Component

  alias MishkaCmsCore.Localized
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Parts

  @doc "The switch of a rule."
  @spec switch(map()) :: map()
  def switch(%{id: id, on: on, label: label}), do: %{id: id, on: on, label: label}

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div class="flex items-center gap-4 px-4 py-3" data-testid={"commerce-rule-#{@entry.id}"}>
      <div class="min-w-0 flex-1">
        <div class="text-[13px] font-bold text-[#17161a]">{@entry.label}</div>
        <div :if={@entry.help} class="mt-0.5 text-xs font-medium text-[#6f6d68]">{@entry.help}</div>
      </div>
      <div :if={@entry.kind == :number} class="flex flex-none items-baseline gap-1.5">
        <span class={["text-xl font-semibold text-[#17161a]", Components.space_font()]}>
          {Localized.number(@entry.value)}
        </span>
        <span :if={@entry.unit} class="text-[11.5px] font-medium text-[#6f6d68]">{@entry.unit}</span>
      </div>
      <Parts.row_buttons
        :if={@table.actions?}
        table={@table}
        record={@record}
        class="flex-none justify-end max-[640px]:[&_button:not([role=switch])]:min-h-11"
      />
    </div>
    """
  end
end
