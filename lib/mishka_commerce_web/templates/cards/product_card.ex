# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Cards.ProductCard do
  @moduledoc """
  A product in the gallery (`MishkaCommerceWeb.Templates.Gallery`, `card_width: 214`):

      %{name: "Drip cone", sub: "Ceramics · 3 variants", photo: nil, swatch: "#e2d6bf", icon: "cup",
        state: :live, price: %Money{}, stock: "24 on the shelf", stock_state: :in_stock,
        dots: ["#8a5a00", "#3a382f"], store: "Kiln & Co."}
  """

  use Phoenix.Component

  alias MishkaCommerceWeb.{Components, Design}

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div
      class="relative flex h-32 items-center justify-center overflow-hidden text-[rgba(58,56,47,0.55)]"
      style={"background: #{@entry[:swatch] || "#f2f1ec"}"}
    >
      <img
        :if={@entry[:photo]}
        src={@entry.photo}
        alt=""
        loading="lazy"
        class="absolute inset-0 size-full object-cover [[data-theme=dark]_&]:[filter:invert(1)_hue-rotate(180deg)]"
      />
      <Components.glyph :if={!@entry[:photo]} name={@entry[:icon] || "box"} size={38} stroke="1.3" />
      <span class="absolute end-2.5 top-2.5">
        <Components.state_pill kind={:product} state={@entry.state} />
      </span>
      <span :if={@entry[:dots]} aria-hidden="true" class="absolute end-2.5 bottom-2.5 flex -space-x-1">
        <span
          :for={dot <- @entry.dots}
          class="size-3.5 rounded-full border-2 border-white"
          style={"background: #{dot}"}
        ></span>
      </span>
    </div>
    <div class="p-3.5">
      <div class="truncate text-[13px] font-bold text-[#17161a]">{@entry.name}</div>
      <div :if={@entry[:sub]} class="mt-0.5 truncate text-[11px] font-medium text-[#6f6d68]">
        {@entry.sub}
      </div>
      <Components.store_label :if={@entry[:store]} name={@entry.store} class="mt-1" />
      <div class="mt-2 flex items-center justify-between gap-2">
        <Components.money money={@entry[:price]} />
        <span
          :if={@entry[:stock]}
          class={["text-[11px] font-bold", Design.entry(:stock, @entry[:stock_state] || :in_stock).fg]}
        >
          {@entry.stock}
        </span>
      </div>
    </div>
    """
  end
end
