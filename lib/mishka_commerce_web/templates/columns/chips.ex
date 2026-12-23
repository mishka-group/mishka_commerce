# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Chips do
  @moduledoc """
  A few short words of a record as chips, such as the collections a product is in:

      column :collections do
        ui do
          type MishkaCommerceWeb.Templates.Columns.Chips
          extra %{of: {ProductRow, :collections}, most: 2}
        end
      end

  `of` makes the words from the record. After `most` of them (2) stands how many more there are, and all are read out and
  shown on hover. With none the cell is a dash.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ColumnType
  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Columns.Extra

  @impl true
  def render(_value, column, record, _ui) do
    words = Extra.read(column, :of, record) || []
    {shown, more} = Enum.split(words, Extra.get(column, :most, 2))
    assigns = %{__changed__: nil, all: Localized.list(words), shown: shown, more: length(more)}

    ~H"""
    <span :if={@shown == []} class="text-[12px] text-[#8a877f]">–</span>
    <span :if={@shown != []} title={@all} class="flex min-w-0 flex-wrap items-center gap-1">
      <span class="sr-only">{@all}</span>
      <Components.chip :for={word <- @shown} class="max-w-full truncate">
        <bdi aria-hidden="true">{word}</bdi>
      </Components.chip>
      <span :if={@more > 0} aria-hidden="true" class="text-[11px] font-bold text-[#6f6d68]">
        {gettext("+{$count}", count: Localized.number(@more))}
      </span>
    </span>
    """
  end
end
