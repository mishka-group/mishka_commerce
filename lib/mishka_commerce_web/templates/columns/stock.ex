# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Stock do
  @moduledoc """
  What is to sell of a product, with one small bar for each variant in the colour of its stock, and what that says in
  words. `extra %{of: {module, function}}` makes of a record:

      %{title: "128 to sell", states: [:in_stock, :low], note: "1 low", tone: :warn}

  or nothing for a record whose stock nobody counts.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ColumnType
  use Phoenix.Component

  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Templates.Columns.Extra

  @impl true
  def render(_value, column, record, _ui) do
    assigns = %{__changed__: nil, stock: Extra.read(column, :of, record)}

    ~H"""
    <span :if={@stock} class="block min-w-0">
      <span class={["block text-[13px] font-semibold text-[#17161a]", Components.space_font()]}>
        {@stock.title}
      </span>
      <span class="mt-1 flex items-center gap-[7px]">
        <span :if={@stock.states != []} aria-hidden="true" class="flex flex-wrap gap-[2px]">
          <span
            :for={state <- @stock.states}
            class={["h-[5px] w-[9px] rounded-[2px]", Design.entry(:stock, state).dot]}
          ></span>
        </span>
        <span class={["truncate text-[11px] font-semibold", Design.tone(@stock.tone).fg]}>
          {@stock.note}
        </span>
      </span>
    </span>
    """
  end
end
