# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.BoxCard do
  @moduledoc "One box (`MishkaCommerce.Delivery.Fragments.BoxList` in `MishkaCommerceWeb.Templates.Gallery`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Catalogue.Margin
  alias MishkaCommerceWeb.Templates.Parts

  @spec entry(map(), map()) :: map()
  def entry(
        %{name: name, size: size, weight_grams: grams, usual: usual, weight_unit: unit} = box,
        _state
      ) do
    %{
      name: name,
      look: box.look,
      size: size,
      weight: Margin.weight(grams, unit),
      usual?: usual
    }
  end

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div id={@id} class="flex items-center gap-[11px] border-b border-[#f0efea] py-2">
      <Components.swatch look={@entry.look} size={30} />
      <div class="min-w-0 flex-1">
        <div class="flex flex-wrap items-center gap-1.5">
          <span class="text-[12.5px] font-bold [overflow-wrap:anywhere] text-[#17161a]"><bdi>{@entry.name}</bdi></span>
          <Components.pill :if={@entry.usual?} entry={Design.pill(:info, gettext("Usual"))} />
        </div>
        <div class={["text-[10.5px] text-[#6f6d68]", Components.mono_font()]}>
          <bdi>{@entry.size}</bdi>
        </div>
      </div>
      <span class="text-xs font-bold whitespace-nowrap text-[#3a382f]">{@entry.weight}</span>
      <Parts.row_buttons
        :if={@table.actions?}
        table={@table}
        record={@record}
        class="ms-auto flex-none justify-end [&>div]:flex-nowrap"
      />
    </div>
    """
  end

  @spec more() :: String.t()
  def more, do: gettext("Show more boxes")

  @spec empty() :: String.t()
  def empty, do: gettext("Without one, a parcel weighs what its items weigh.")
end
