# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Spark do
  @moduledoc """
  A short run of numbers as small bars, the last one strong, such as a product's last weeks. The field of
  the column's name is the list; `extra %{words: …}` is what it says to a screen reader and on hover, a field or `{module, function}`
  of the record.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ColumnType
  use Phoenix.Component

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Columns.Extra

  @impl true
  def render(_joined, column, record, _ui) do
    values = Map.get(record, column.name) || []

    assigns = %{
      __changed__: nil,
      values: values,
      words: Extra.read(column, :words, record) || Enum.join(values, ", ")
    }

    ~H"""
    <Components.spark :if={@values != []} values={@values} label={@words} />
    """
  end
end
