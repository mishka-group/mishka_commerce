# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Product do
  @moduledoc """
  A product's picture, its name and one muted line. The value is the name; `extra` names where the rest
  is read from: `sub`, `photo`, `swatch` and `icon`, each a field or `{module, function}` of the record.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ColumnType
  use Phoenix.Component

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Columns.Extra

  @impl true
  def render(value, column, record, _ui) do
    assigns = %{
      __changed__: nil,
      name: value,
      sub: Extra.read(column, :sub, record),
      photo: Extra.read(column, :photo, record),
      swatch: Extra.read(column, :swatch, record),
      icon: Extra.read(column, :icon, record) || "box"
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-3">
      <Components.swatch photo={@photo} swatch={@swatch} icon={@icon} size={40} />
      <span class="min-w-0">
        <span class="block truncate text-[13px] font-bold text-[#17161a]"><bdi>{@name}</bdi></span>
        <span :if={@sub} class="block truncate text-[11px] font-medium text-[#6f6d68]">{@sub}</span>
      </span>
    </span>
    """
  end
end
