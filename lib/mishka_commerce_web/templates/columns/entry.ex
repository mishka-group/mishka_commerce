# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Entry do
  @moduledoc """
  One line of a ledger or a list of notes: a tinted icon, what it was, and a muted line. `extra entry:` is
  `{module, function}` that makes, from the record, `%{icon: _, tone: _, title: _, note: _}`; without an
  `icon` the words stand alone, and wrap instead of being cut.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ColumnType
  use Phoenix.Component

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Columns.Extra

  @impl true
  def render(_value, column, record, _ui) do
    assigns = %{__changed__: nil, entry: Extra.read(column, :entry, record)}

    ~H"""
    <span class="flex min-w-0 items-center gap-2.5">
      <Components.tile
        :if={@entry[:icon]}
        icon={@entry.icon}
        tone={@entry[:tone] || :mute}
        size={28}
      />
      <span class="min-w-0">
        <span class={[
          "block text-[12.5px] font-bold text-[#17161a]",
          (@entry[:icon] && "truncate") || "whitespace-pre-line [overflow-wrap:anywhere]"
        ]}>
          <bdi>{@entry.title}</bdi>
        </span>
        <span
          :if={@entry[:note]}
          class="block text-[11.5px] font-medium [overflow-wrap:anywhere] text-[#6f6d68]"
        >
          <bdi>{@entry.note}</bdi>
        </span>
      </span>
    </span>
    """
  end
end
