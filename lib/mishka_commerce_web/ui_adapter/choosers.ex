# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.UIAdapter.Choosers do
  @moduledoc """
  The fields a look is chosen with: the browser's colour control, a colour to press and an icon to press. The CMS turns its
  admin over for the dark theme, so what shows a colour is turned back.
  """

  use Phoenix.Component

  import MishkaCommerceWeb.UIAdapter.Pieces, only: [defaults: 2]

  alias MishkaCommerceWeb.{Components, Design}

  @focus "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#5b57d6]"
  @focus_within "has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-offset-2 has-[:focus-visible]:outline-[#5b57d6]"

  @doc "The browser's own colour control, which speaks only `#rrggbb`. `label` is read by a screen reader."
  def color_input(assigns) do
    assigns =
      assigns
      |> defaults(disabled: false, phx_debounce: 200)
      |> assign(look: [Design.upright(), @focus])

    ~H"""
    <input
      type="color"
      id={@id}
      name={@name}
      value={@value}
      aria-label={@label}
      title={@label}
      disabled={@disabled}
      phx-debounce={@phx_debounce}
      class={[
        "h-[34px] w-[42px] flex-none cursor-pointer rounded-[9px] border border-[#ecebe6] bg-white p-[3px] disabled:cursor-not-allowed disabled:opacity-50 max-[640px]:h-11 max-[640px]:w-12 [&::-moz-color-swatch]:rounded-[6px] [&::-moz-color-swatch]:border-none [&::-webkit-color-swatch-wrapper]:p-0 [&::-webkit-color-swatch]:rounded-[6px] [&::-webkit-color-swatch]:border-none",
        @look
      ]}
    />
    """
  end

  @doc "A colour to press, one of several with one `name`. A `value` that is no colour is drawn as its `label`."
  def color_choice(assigns) do
    assigns =
      assigns
      |> defaults(checked: false, disabled: false)
      |> assign(
        color?: String.starts_with?(assigns.value, "#"),
        turned: Design.upright(),
        focus: @focus_within
      )

    ~H"""
    <label
      title={@label}
      class={[
        "relative inline-flex h-[26px] min-w-[26px] flex-none cursor-pointer items-center justify-center rounded-[8px] border max-[640px]:h-9 max-[640px]:min-w-9",
        @focus,
        (@checked && "border-[#17161a] ring-1 ring-[#17161a]") || "border-[#dcdad3]",
        @disabled && "cursor-not-allowed opacity-50"
      ]}
    >
      <input
        type="radio"
        id={@id}
        name={@name}
        value={@value}
        checked={@checked}
        disabled={@disabled}
        aria-label={@label}
        class="absolute inset-0 m-0 size-full cursor-pointer opacity-0"
      />
      <span
        :if={@color?}
        aria-hidden="true"
        class={["absolute inset-[2px] rounded-[5px]", @turned]}
        style={"background: #{@value}"}
      ></span>
      <span
        :if={!@color?}
        aria-hidden="true"
        class="px-2 text-[11px] font-bold whitespace-nowrap text-[#5c5a54]"
      >
        {@label}
      </span>
    </label>
    """
  end

  @doc "An icon to press, one of several with one `name`. An empty `value` is the icon it has when nobody chooses."
  def icon_choice(assigns) do
    assigns =
      assigns
      |> defaults(checked: false, disabled: false, words: nil)
      |> assign(focus: @focus_within)

    ~H"""
    <label
      title={@label}
      class={[
        "relative inline-flex h-[38px] min-w-[38px] flex-none cursor-pointer items-center justify-center gap-1.5 rounded-[10px] border max-[640px]:h-11 max-[640px]:min-w-11",
        @focus,
        (@checked && "border-[#5b57d6] bg-[#f2f1fc] text-[#4f4bcc]") ||
          "border-[#ecebe6] bg-white text-[#5c5a54] hover:bg-[#f7f6f3]",
        @disabled && "cursor-not-allowed opacity-50"
      ]}
    >
      <input
        type="radio"
        id={@id}
        name={@name}
        value={@value}
        checked={@checked}
        disabled={@disabled}
        aria-label={@label}
        class="absolute inset-0 m-0 size-full cursor-pointer opacity-0"
      />
      <Components.look_icon :if={@icon} name={@icon} size={18} />
      <span :if={@words} class="pe-2.5 text-[11.5px] font-bold">{@words}</span>
    </label>
    """
  end
end
