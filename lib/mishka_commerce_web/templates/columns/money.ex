# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Money do
  @moduledoc """
  An amount (`MishkaCommerce.Money`) in the reader's way of writing it, in the column's `align`.
  `extra %{sub: …}` puts a muted line under it, as `MishkaCommerceWeb.Templates.Columns.Lines` does.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ColumnType
  use Phoenix.Component

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Columns.Extra

  @impl true
  def render(value, column, record, _ui) do
    assigns = %{__changed__: nil, money: value, sub: Extra.read(column, :sub, record)}

    ~H"""
    <Components.money money={@money} />
    <span :if={@sub} class="block truncate text-[11px] font-medium text-[#6f6d68]">{@sub}</span>
    """
  end
end
