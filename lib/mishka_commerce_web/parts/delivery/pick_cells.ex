# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.PickCells do
  @moduledoc """
  The cells of the pick list (`MishkaCommerce.Delivery.PickRow`). The tick is for the eyes of who picks: it stays in the browser and says nothing to the store.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Orders.OrderWords

  @doc "What to take, with a box to tick once it is taken."
  @spec item(map()) :: Phoenix.LiveView.Rendered.t()
  def item(row) do
    assigns = %{
      __changed__: nil,
      id: row.id,
      name: row.name,
      look: row.look,
      more: Bidi.dotted([row.options, row.sku])
    }

    ~H"""
    <label
      class="group flex min-w-0 cursor-pointer items-center gap-3"
      id={"pick-" <> @id}
      phx-update="ignore"
    >
      <input
        type="checkbox"
        class="size-6 flex-none cursor-pointer rounded-md accent-[#0e7a5a]"
        aria-label={gettext("{$item}: taken off the shelf", item: @name)}
      />
      <Components.swatch look={@look} size={40} />
      <span class="min-w-0 group-has-checked:text-[#8a877f] group-has-checked:line-through">
        <span class="block text-[13px] font-semibold [overflow-wrap:anywhere]"><bdi>{@name}</bdi></span>
        <span class="block text-[11px] font-medium text-[#6f6d68]">{@more}</span>
      </span>
    </label>
    """
  end

  @doc "How many of it, and for how many orders."
  @spec pieces(map()) :: Phoenix.LiveView.Rendered.t()
  def pieces(%{pieces: pieces, orders: orders}) do
    assigns = %{
      __changed__: nil,
      pieces: Localized.number(pieces),
      orders: OrderWords.orders(orders)
    }

    ~H"""
    <span class={["block text-[19px] font-semibold text-[#17161a]", Components.space_font()]}>
      {@pieces}
    </span>
    <span class="block text-[11px] font-medium text-[#6f6d68]">{@orders}</span>
    """
  end
end
