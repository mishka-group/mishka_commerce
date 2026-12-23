# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Product do
  @moduledoc """
  A product's picture, its name and one muted line. The value is the name; `extra` names where the rest
  is read from: `sub`, `mark` (words in colour before it), and `look`
  (`MishkaCommerce.Catalogue.Look`), each a field or `{module, function}` of the record. `plain: true` draws no picture, for
  a variant beside its product, and `tile: 30` a small one: its photo, or its colour with no icon.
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
      look: Extra.read(column, :look, record),
      plain?: Extra.get(column, :plain, false),
      tile: Extra.get(column, :tile, nil)
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-3">
      <Components.swatch :if={!@plain? && !@tile} look={@look} size={40} />
      <Components.swatch :if={@tile} look={@look} size={@tile} icon_size={0} class="rounded-[9px]!" />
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
