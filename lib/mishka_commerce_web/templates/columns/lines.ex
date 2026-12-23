# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Lines do
  @moduledoc """
  A value with one muted line under it, such as a customer and their city:

      column :customer_name do
        ui do
          type MishkaCommerceWeb.Templates.Columns.Lines
          extra %{sub: :city, phone: :title}
        end
      end

  `sub` is a field, or `{module, function}` of the record; `mono: true` draws the value as a number of an
  order or a code is drawn.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ColumnType
  use Phoenix.Component

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Columns.Extra

  @impl true
  def render(value, column, record, _ui) do
    assigns = %{
      __changed__: nil,
      value: value,
      sub: Extra.read(column, :sub, record),
      mono: Extra.get(column, :mono, false)
    }

    ~H"""
    <span class={[
      "block truncate font-bold text-[#17161a]",
      (@mono && ["text-[12px]", Components.mono_font()]) || "text-[13px]"
    ]}>
      <bdi>{@value}</bdi>
    </span>
    <span
      :if={@sub}
      class="block truncate text-[11px] font-medium text-[#6f6d68] max-[980px]:whitespace-normal"
    >{@sub}</span>
    """
  end
end
