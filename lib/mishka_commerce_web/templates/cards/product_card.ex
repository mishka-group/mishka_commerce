# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Cards.ProductCard do
  @moduledoc """
  A product in the gallery (`MishkaCommerceWeb.Templates.Gallery`, `card_width: 214`):

      %{name: "Drip cone", sub: "Ceramics · 3 variants", photo: nil, swatch: "#e2d6bf", icon: "cup",
        state: :live, price: %Money{}, stock: "24 on the shelf", stock_state: :in_stock,
        dots: ["#8a5a00", "#3a382f"], store: "Kiln & Co."}

  `mark` is words in colour before `sub`, `price` may be a pair, and with `stock_states`, `stock_note` and `stock_tone`
  the stock has a bar for each variant and says what they mean, as `MishkaCommerceWeb.Templates.Columns.Stock` does.
  """

  use Phoenix.Component

  alias MishkaCommerceWeb.{Components, Design, Shared}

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
      <div class="truncate text-[13px] font-bold text-[#17161a] max-[980px]:whitespace-normal">
        {@entry.name}
      </div>
      <div
        :if={@entry[:sub]}
        class="mt-0.5 truncate text-[11px] font-medium text-[#6f6d68] max-[980px]:whitespace-normal"
      >
        <b :if={@entry[:mark]} class="me-1 font-bold text-[#4f4bcc]">{@entry.mark}</b>{@entry.sub}
      </div>
      <Components.store_label :if={@entry[:store]} name={@entry.store} class="mt-1" />
      <div class="mt-2 flex items-center justify-between gap-2">
        <Components.money :if={!is_tuple(@entry[:price])} money={@entry[:price]} />
        <span
          :if={is_tuple(@entry[:price])}
          class={["truncate text-[12.5px] font-semibold text-[#17161a]", Components.space_font()]}
        >
          {Shared.Money.words(@entry.price)}
        </span>
        <span
          :if={@entry[:stock]}
          class={["flex-none text-[11px] font-bold", stock_tone(@entry)]}
        >
          {@entry.stock}
        </span>
      </div>
      <div :if={@entry[:stock_note]} class="mt-1.5 flex items-center justify-between gap-2">
        <span aria-hidden="true" class="flex flex-wrap gap-[2px]">
          <span
            :for={state <- @entry[:stock_states] || []}
            class={["h-[5px] w-[9px] rounded-[2px]", Design.entry(:stock, state).dot]}
          ></span>
        </span>
        <span class={["flex-none text-[11px] font-semibold", stock_tone(@entry)]}>
          {@entry.stock_note}
        </span>
      </div>
    </div>
    """
  end

  defp stock_tone(%{stock_tone: tone}), do: Design.tone(tone).fg

  defp stock_tone(%{stock_state: state}) when is_atom(state) and not is_nil(state),
    do: Design.entry(:stock, state).fg

  defp stock_tone(_entry), do: Design.entry(:stock, :in_stock).fg
end
