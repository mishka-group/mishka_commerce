# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.StatePill do
  @moduledoc """
  A state in the words and colour of `MishkaCommerceWeb.Design`:

      extra %{kind: :payment, phone: :pill}
  """

  @behaviour MishkaGervaz.Table.Behaviours.ColumnType
  use Phoenix.Component

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Columns.Extra

  @impl true
  def render(value, column, _record, _ui) do
    assigns = %{__changed__: nil, state: value, kind: Extra.get(column, :kind)}

    ~H"""
    <Components.state_pill :if={@state} kind={@kind} state={@state} />
    """
  end
end
