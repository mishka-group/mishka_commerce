# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Product do
  @moduledoc """
  A product's picture, its name and one muted line. The value is the name; `extra` names where the rest
  is read from: `sub`, `mark` (words in colour before it), `photo`, `swatch` and `icon`, each a field or
  `{module, function}` of the record. `plain: true` draws no picture, for a variant beside its product.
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
      mark: Extra.read(column, :mark, record),
      photo: Extra.read(column, :photo, record),
      plain?: Extra.get(column, :plain, false),
      swatch: Extra.read(column, :swatch, record),
      icon: Extra.read(column, :icon, record) || "box"
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-3">
      <Components.swatch :if={!@plain?} photo={@photo} swatch={@swatch} icon={@icon} size={40} />
      <span class="min-w-0">
        <span class="block truncate text-[13px] font-bold text-[#17161a] max-[980px]:whitespace-normal"><bdi>{@name}</bdi></span>
        <span
          :if={@sub}
          class="block truncate text-[11px] font-medium text-[#6f6d68] max-[980px]:whitespace-normal"
        >
          <b :if={@mark} class="me-1 font-bold text-[#4f4bcc]">{@mark}</b>{@sub}
        </span>
      </span>
    </span>
    """
  end
end
