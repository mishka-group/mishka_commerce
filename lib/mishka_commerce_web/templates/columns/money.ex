# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Money do
  @moduledoc """
  An amount (`MishkaCommerce.Amount`) in the reader's way of writing it, in the column's `align`.
  A pair of them, `{from, to}`, reads "$28.00 to $32.00". `extra %{sub: …}` puts a muted line under it, as `MishkaCommerceWeb.Templates.Columns.Lines` does.
  `struck` is what it was before, struck through beside it: words, or nothing.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ColumnType
  use Phoenix.Component

  alias MishkaCommerceWeb.{Components, Shared}
  alias MishkaCommerceWeb.Templates.Columns.Extra

  @impl true
  def render(value, column, record, _ui) do
    assigns = %{
      __changed__: nil,
      money: value,
      sub: Extra.read(column, :sub, record),
      struck: Extra.read(column, :struck, record)
    }

    ~H"""
    <Components.money :if={!is_tuple(@money)} money={@money} />
    <span
      :if={is_tuple(@money)}
      class={["block truncate font-semibold", Components.space_font()]}
    >
      {Shared.Money.words(@money)}
    </span>
    <s :if={@struck} class="ms-1 text-[11px] font-medium text-[#6f6d68]">{@struck}</s>
    <span
      :if={@sub}
      class="block truncate text-[11px] font-medium text-[#6f6d68] max-[980px]:whitespace-normal"
    >{@sub}</span>
    """
  end
end
