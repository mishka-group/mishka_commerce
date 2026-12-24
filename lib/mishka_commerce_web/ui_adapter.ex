# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.UIAdapter do
  @moduledoc """
  The mishka_gervaz UI adapter of the Commerce admin pages: `ui_adapter MishkaCommerceWeb.UIAdapter` in the
  `presentation` of every Commerce table and form.

  Gervaz separates two things: a **template** decides where things go, an **adapter** how each piece looks.
  This is the adapter, and with `ui_adapter/` the only place of the admin that writes an `<input>`.

  It falls back to `MishkaCmsCoreWeb.UIAdapters.Admin`, which draws the same design system: the warm greys,
  the indigo, Space Grotesk. So a stock piece is overridden only where the Commerce design draws it another
  way, and an override is the stock piece with other classes wherever that is enough.

    * `icon/1`, `button/1`, `empty_state/1`: the design's own icons by name (`MishkaCommerceWeb.UIAdapter.Icons`);
      a `hero-*` name still goes to the stock piece.
    * `dropdown/1`: the menu of a row, its button named for a screen reader and its actions as plain lines.
    * `window/1`, `drawer/1`: the design's head with a tile, a bordered close button and a foot on warm grey.
    * `field_group/1`, `field_wrapper/1`, `field_error/1`: no box round a group, a 12px dark label, the help
      and the error under the control.
    * `text_input/1`, `number_input/1`, `select/1`, `search_select/1`, `date_input/1`, `datetime_input/1`,
      `time_input/1`, `textarea/1`, `password_input/1`: a 42px white box with a unit in grey words beside it.
    * `toggle_input/1`: the switch as a card, or as a plain row in a card of switches (`look: :row`).
    * `choice_cards/1`, `segmented_control/1`, `checkbox/1`: cards with a ring, one track, chips.
    * `step_indicator/1` with `tabs: true`, `alert/1` with `type: :neutral`, `question/1` with nothing to type.

  The pieces the design has and gervaz has not (a pill, a chip, tabs with counts, the money box) are in
  `MishkaCommerceWeb.UIAdapter.Pieces`, each called on this module.

  ## What a field may ask of its look

  In its `ui` `extra`, a map or `fn state -> map end`:

    * `look: :row` on a `:toggle`: a row of a card of switches, with no box of its own;
    * `look: :track` on a `:segmented` or a `:choice_cards` field: one grey track, for two to five short
      words;
    * `saves: :at_once` on a `:toggle`: a press saves the form, as the switches of a settings card do.
  """

  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerceWeb.UIAdapter.{Choosers, Icons, Pieces}
  alias MishkaGervaz.UIAdapters.Tailwind
  alias Phoenix.LiveView.JS

  use MishkaGervaz.Behaviours.UIAdapter,
    fallback: MishkaCmsCoreWeb.UIAdapters.Admin,
    pieces: [
      :glyph,
      :pill,
      :chip,
      :filter_chip,
      :tab_strip,
      :toggle_row,
      :money_input,
      :cell_input,
      :secret_input,
      :hidden_input,
      :tick_card,
      :picture_card,
      :drawer_foot,
      :add_row,
      :remove_row,
      :menu_item,
      :facts,
      :info,
      :section_title,
      :color_input,
      :color_choice,
      :icon_choice
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCommerceWeb.UIAdapter.Pieces,
    only: [field_class: 0, space_font: 0, mono_font: 0, defaults: 2, passed: 1]

  defdelegate glyph(assigns), to: Pieces
  defdelegate pill(assigns), to: Pieces
  defdelegate chip(assigns), to: Pieces
  defdelegate filter_chip(assigns), to: Pieces
  defdelegate tab_strip(assigns), to: Pieces
  defdelegate toggle_row(assigns), to: Pieces
  defdelegate money_input(assigns), to: Pieces
  defdelegate cell_input(assigns), to: Pieces
  defdelegate secret_input(assigns), to: Pieces
  defdelegate hidden_input(assigns), to: Pieces
  defdelegate tick_card(assigns), to: Pieces
  defdelegate picture_card(assigns), to: Pieces
  defdelegate drawer_foot(assigns), to: Pieces
  defdelegate add_row(assigns), to: Pieces
  defdelegate remove_row(assigns), to: Pieces
  defdelegate menu_item(assigns), to: Pieces
  defdelegate facts(assigns), to: Pieces
  defdelegate info(assigns), to: Pieces
  defdelegate section_title(assigns), to: Pieces
  defdelegate color_input(assigns), to: Choosers
  defdelegate color_choice(assigns), to: Choosers
  defdelegate icon_choice(assigns), to: Choosers

  def icon(%{name: name} = assigns) when is_binary(name) do
    case Icons.path(name) do
      nil -> super(assigns)
      _path -> assigns |> defaults(class: nil) |> Pieces.glyph()
    end
  end

  def icon(assigns), do: super(assigns)

  @button "inline-flex h-9 max-sm:h-11 cursor-pointer items-center justify-center gap-[7px] rounded-[10px] border border-[#ecebe6] bg-white px-[13px] text-[12px] font-bold text-[#3a382f] transition-colors hover:border-[#dcdad3] hover:bg-[#f7f6f3] disabled:cursor-not-allowed disabled:opacity-50 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#5b57d6]"
  @main "inline-flex h-10 max-sm:h-11 cursor-pointer items-center justify-center gap-2 rounded-[11px] border-0 bg-[linear-gradient(140deg,#625ee0,#4f4bcc)] px-[17px] text-[13px] font-bold text-white transition-[filter] hover:brightness-105 disabled:cursor-not-allowed disabled:opacity-50 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#5b57d6]"
  @danger "inline-flex h-10 max-sm:h-11 cursor-pointer items-center justify-center gap-2 rounded-[11px] border-0 bg-[#b3445c] px-[17px] text-[13px] font-bold text-white transition-colors hover:bg-[#9c3a50] disabled:cursor-not-allowed disabled:opacity-50 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#b3445c]"

  @menu_items "[&_button]:h-9 [&_button]:max-sm:h-11 [&_button]:w-full [&_button]:justify-start [&_button]:gap-2.5 [&_button]:rounded-[9px] [&_button]:border-0 [&_button]:bg-transparent [&_button]:px-2.5 [&_button]:text-[12.5px] [&_button]:font-semibold"

  @doc """
  The menu of a row: a button with three dots, and its actions one under the other in the browser's top layer, so no card or
  scrolling frame cuts it off. Escape, a press outside and a press on an action close it, as on the stock piece.
  Its arrow keys are the stock menu's too, from the gervaz that has them.
  """
  def dropdown(assigns) do
    assigns = assign(assigns, :menu, "commerce-menu-#{System.unique_integer([:positive])}")

    ~H"""
    <div class="relative inline-block text-start">
      <button
        id={@menu <> "-trigger"}
        type="button"
        aria-label={gettext("Actions")}
        aria-haspopup="menu"
        aria-controls={@menu}
        popovertarget={@menu}
        style={"anchor-name: --#{@menu}"}
        class="grid size-[30px] max-sm:size-11 place-items-center rounded-[8px] text-[#6f6d68] transition-colors hover:bg-[#f2f1ed] hover:text-[#17161a] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#5b57d6]"
        phx-click-away={
          JS.remove_attribute("popover", to: "##{@menu}")
          |> JS.set_attribute({"popover", "auto"}, to: "##{@menu}")
        }
      >
        <Pieces.glyph name="dots" size={16} stroke="3" />
      </button>
      <div
        id={@menu}
        phx-hook={menu_keys()}
        popover="auto"
        style={"position-anchor: --#{@menu}; position-area: block-end span-inline-start; position-try-fallbacks: flip-block"}
        class={[
          "w-[210px] overflow-hidden rounded-[14px] border border-[#ecebe6] bg-white p-1.5 text-inherit shadow-[0_18px_44px_rgba(30,28,24,0.16)] supports-[position-area:block-end]:m-0 supports-[position-area:block-end]:mt-2",
          menu_items()
        ]}
      >
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  @doc """
  A button with a design icon, or in one of the design's three looks: `look: :main` (the one thing a page or
  a window is for), `:danger` (what cannot be taken back) and `:plain`. `form` names the form it submits, for
  a button in a window's foot. A button with none of them is the stock one.
  """
  def button(%{look: look} = assigns) when look in [:main, :danger, :plain],
    do: assigns |> assign(:class, look_class(look)) |> design_button()

  def button(%{icon: icon} = assigns) when is_binary(icon) do
    case Icons.path(icon) do
      nil -> super(assigns)
      _path -> design_button(assigns)
    end
  end

  def button(assigns), do: super(assigns)

  defp menu_items, do: @menu_items

  # gervaz 0.0.16 has no keys for a menu: Tab goes through the actions there.
  defp menu_keys do
    if Code.ensure_loaded?(Tailwind) and function_exported?(Tailwind, :menu_hook, 0),
      do: Function.capture(Tailwind, :menu_hook, 0).()
  end

  defp look_class(:main), do: @main
  defp look_class(:danger), do: @danger
  defp look_class(:plain), do: @button

  defp design_button(assigns) do
    assigns =
      assigns
      |> defaults(
        id: nil,
        label: nil,
        type: "button",
        class: nil,
        icon: nil,
        form: nil,
        inner_block: []
      )
      |> then(&assign(&1, :passed, Map.merge(passed(&1), &1[:rest] || %{})))

    ~H"""
    <button
      id={@id}
      type={@type}
      form={@form}
      class={@class || look_class(:plain)}
      title={@label}
      {@passed}
    >
      <Pieces.glyph :if={@icon} name={@icon} size={14} />
      <span :if={@label not in [nil, ""]} class="lbl">{@label}</span>
      {render_slot(@inner_block)}
    </button>
    """
  end

  @doc """
  The stock window in the design's chrome: a 42px tile, a 19px title, a bordered close button and a foot on
  the warm grey. On a phone it fills the screen with its foot under the thumb. A tabs form's strip runs across
  its whole width, right under the head. `class` sets the width; `tone` colours the tile.
  """
  def window(assigns) do
    assigns
    |> defaults(
      tone: :info,
      radius_class: "sm:rounded-[20px]",
      head_class: "flex flex-none items-start gap-[13px] px-6 pt-5 pb-3.5",
      tile_class: "grid size-[42px] flex-none place-items-center rounded-[13px]",
      icon_class: "size-[19px]",
      title_class: [
        space_font(),
        "m-0 text-[19px] leading-[1.45] font-semibold tracking-[-0.01em] text-[#17161a]"
      ],
      sub_class: "m-0 mt-0.5 text-[12.5px] font-medium text-[#6f6d68]",
      close_class:
        "grid size-[34px] flex-none place-items-center rounded-[10px] border border-[#ecebe6] bg-white text-[#5c5a54] transition-colors hover:bg-[#f6f5f2] hover:text-[#1b1a18]",
      close_icon: "x",
      close_icon_class: "size-[14px] [stroke-width:2]",
      body_class: [
        "px-6 pt-[18px] pb-5",
        "[&_[data-role=gervaz-form-steps]]:-mx-6 [&_[data-role=gervaz-form-steps]]:mb-[18px] [&_[data-role=gervaz-form-steps]]:border-b [&_[data-role=gervaz-form-steps]]:border-[#f0efea] [&_[data-role=gervaz-form-steps]]:-mt-[18px] [&_[data-role=gervaz-form-steps]]:px-6 [&_[data-role=gervaz-form-steps]]:pt-0",
        "[&_form_.grid.gap-4]:gap-y-[15px] [&_.grid>div:has(>[data-role=gervaz-hidden-field]:only-child)]:hidden"
      ],
      footer_class:
        "flex flex-wrap items-center gap-2.5 border-t border-[#f0efea] bg-[#faf9f6] px-6 py-3.5",
      footer_fill: false
    )
    |> assign(:class, [
      assigns[:class] || "sm:w-[min(560px,calc(100vw-48px))]",
      "max-sm:inset-0 max-sm:h-dvh max-sm:max-h-dvh max-sm:w-full max-sm:[&>div[aria-hidden=true]:not([tabindex])]:hidden"
    ])
    |> super()
  end

  @doc """
  The stock drawer in the design's chrome: 540px wide with square corners, a Space Grotesk title, round
  chips, a bordered close button and a foot on the warm grey. A page asks for it with
  `ui={MishkaCommerceWeb.UIAdapter}` on the core's `Windows.drawer`.
  """
  def drawer(assigns) do
    assigns
    |> defaults(
      radius_class: "rounded-t-[18px] sm:rounded-none",
      head_class:
        "flex flex-none items-start gap-3 border-b border-[#f0efea] px-[22px] pt-5 pb-4 [&_[data-role=gervaz-panel-chip]]:rounded-[20px] [&_[data-role=gervaz-panel-chip]]:px-2.5",
      title_class: [
        space_font(),
        "m-0 text-[17px] leading-[1.45] font-semibold tracking-[-0.01em] text-[#17161a]"
      ],
      sub_class: "m-0 mt-0.5 text-[12px] leading-[1.45] font-medium text-[#6f6d68]",
      close_class:
        "grid size-8 flex-none place-items-center rounded-[9px] border border-[#ecebe6] bg-white text-[#5c5a54] transition-colors hover:bg-[#f6f5f2] hover:text-[#1b1a18]",
      close_icon: "x",
      close_icon_class: "size-[14px] [stroke-width:2]",
      body_class: "px-[22px] py-[18px] text-[13px] leading-[1.45]",
      footer_class:
        "flex flex-wrap items-center justify-end gap-2 border-t border-[#f0efea] bg-[#faf9f6] px-[22px] py-3.5",
      footer_fill: false
    )
    |> assign(:class, [
      assigns[:class] || "sm:w-[min(540px,100vw)]",
      "sm:shadow-[-18px_0_44px_rgba(30,28,24,0.18)]!"
    ])
    |> super()
  end

  @doc "A group of fields with no box: the design lays them straight in the window. A group's own `class` wins."
  def field_group(assigns),
    do:
      assigns
      |> defaults(
        class: [
          "m-0 border-0 p-0 [&>legend]:px-0! [&>legend]:text-[15px]!",
          "[&>legend]:font-['Space_Grotesk',sans-serif]"
        ]
      )
      |> super()

  @doc """
  The stock wrapper in the design's type: a 12px dark label 5px over its control, the help under it. The
  label of a switch is not drawn above it, since its card or row reads it (`toggle_input/1`), nor the one of a
  field type that heads itself (`data-heads-itself`). A `:multi_select`'s boxes wrap as chips.
  """
  def field_wrapper(assigns) do
    assigns
    |> defaults(
      class: [
        "flex flex-col gap-[5px] [&:has([role=switch])>label]:hidden [&:has([data-heads-itself])>label]:hidden [&_[data-invalid]:has([data-role=commerce-money-input])]:ring-0 [&_[data-invalid]_[data-role=commerce-money-input]>input]:border-[#c0392b] [&_[data-role=gervaz-boolean-control]]:py-0",
        "[&_[data-role=gervaz-multi-select]]:flex-row [&_[data-role=gervaz-multi-select]]:flex-wrap [&_[data-role=gervaz-multi-select]]:gap-[7px] [&_[data-role=gervaz-multi-select]]:py-0",
        "[&_[data-role=gervaz-input-units]]:bg-white [&_[data-role=gervaz-input-prefix]]:text-xs [&_[data-role=gervaz-input-prefix]]:text-[#6f6d68] [&_[data-role=gervaz-input-suffix]]:text-xs [&_[data-role=gervaz-input-suffix]]:text-[#6f6d68]"
      ],
      label_class:
        "flex items-center gap-[5px] text-xs leading-[1.45] font-bold text-[#3a382f] [&>span]:ms-0 [&>span]:text-[#c8546d]",
      description_class: "text-[11.5px] leading-[1.45] font-medium text-[#6f6d68]"
    )
    |> super()
  end

  @doc "The sentences of what is wrong, right under the control, in the design's red. Read out as they come."
  def field_error(assigns) do
    assigns = defaults(assigns, errors: [], class: nil, id: nil)

    ~H"""
    <div :if={@errors != []} id={@id} role="alert" class={@class}>
      <p
        :for={error <- @errors}
        class="m-0 text-[11.5px] leading-[1.45] font-bold text-[#a23a52]"
      >
        {error}
      </p>
    </div>
    """
  end

  @doc """
  A text box in the design's field. A box that is full says how much it takes, since the browser drops what is
  typed after it. A search box of a filter bar keeps the stock look.
  """
  def text_input(%{search: true} = assigns), do: super(assigns)

  def text_input(assigns) do
    assigns
    |> defaults(class: [field_class(), " h-[42px] px-[13px] font-medium"])
    |> super()
    |> Pieces.with_limit(assigns)
  end

  @doc "A number box in the design's field, its digits in the mono type."
  def number_input(%{search: true} = assigns), do: super(assigns)

  def number_input(assigns),
    do: assigns |> defaults(class: digits_class()) |> super()

  @doc "A day in the design's field."
  def date_input(%{search: true} = assigns), do: super(assigns)
  def date_input(assigns), do: assigns |> defaults(class: digits_class()) |> super()

  @doc "A day and a time in the design's field."
  def datetime_input(%{search: true} = assigns), do: super(assigns)
  def datetime_input(assigns), do: assigns |> defaults(class: digits_class()) |> super()

  @doc "A time of day in the design's field."
  def time_input(%{search: true} = assigns), do: super(assigns)
  def time_input(assigns), do: assigns |> defaults(class: digits_class()) |> super()

  defp digits_class, do: [field_class(), "h-[42px] px-[13px]", mono_font()]

  @doc """
  A password field: the box of a secret (`MishkaCommerceWeb.UIAdapter.Pieces.secret_input/1`), which writes no
  value. Whether one is kept is read from the form's record, never taken from the caller.
  """
  def password_input(%{state: %{form: %{data: data}} = state, field: %{field: name}} = assigns) do
    kept =
      if is_struct(data),
        do: data |> Map.get(name) |> Secret.kept(Secret.place(data, name)),
        else: false

    assigns
    |> assign(
      kept: kept,
      round: Pieces.round(state)
    )
    |> Pieces.secret_input()
  end

  def password_input(assigns), do: assigns |> assign(:kept, false) |> Pieces.secret_input()

  @doc "A select in the design's field, its choice in semibold."
  def select(%{search: true} = assigns), do: super(assigns)

  def select(assigns),
    do: assigns |> defaults(class: [field_class(), "h-[42px] ps-[10px] font-semibold"]) |> super()

  @doc "A search-and-pick box in the design's field. A filter bar's keeps the stock look."
  def search_select(%{search: true} = assigns), do: super(assigns)

  def search_select(assigns),
    do: assigns |> defaults(class: [field_class(), "h-[42px] px-[13px] font-medium"]) |> super()

  @doc "A text area in the design's field. One with an `extra` (a code box, a rich text) is the core's."
  def textarea(%{extra: %{} = extra} = assigns) when map_size(extra) > 0, do: super(assigns)

  def textarea(assigns) do
    assigns
    |> defaults(class: [field_class(), "block px-[13px] py-[10px] leading-[1.5] font-medium"])
    |> super()
    |> Pieces.with_limit(assigns)
  end

  @doc """
  A switch with its field's label and note. On its own it is the design's card, the whole of which turns it;
  with `extra: %{look: :row}` a row of a card of switches (`MishkaCommerceWeb.UIAdapter.Pieces.toggle_row/1`).
  With `saves: :at_once` a press saves the form (`Phoenix.LiveView.JS`), so a settings card needs no Save. A
  switch with no label (a key of a `:key_map`) is the stock one.
  """
  def toggle_input(%{label: label} = assigns) when is_binary(label) and label != "" do
    extra = Map.get(assigns, :extra) || %{}

    assigns
    |> defaults(id: nil, note: nil, checked: false, disabled: false, class: nil)
    |> then(&assign(&1, :class, [&1.class, extra[:look] != :row && toggle_card()]))
    |> saving(extra)
    |> Pieces.toggle_row()
  end

  def toggle_input(assigns), do: super(assigns)

  defp toggle_card, do: "rounded-[12px] border border-[#ecebe6] bg-[#faf9f6] px-3 py-2.5"

  defp saving(assigns, %{saves: :at_once}),
    do: assign(assigns, :"phx-change", JS.dispatch("submit", to: {:closest, "form"}))

  defp saving(assigns, _extra), do: assigns

  @doc """
  One choice as the design's cards: a ring, the label and its note, three to a row and one on a phone; two
  choices share the row. The radios are the stock ones, so a form reads them as it reads the stock cards.
  `extra: %{look: :track}` draws the short words of a small choice on one grey track instead.
  """
  def choice_cards(%{extra: %{look: :track}} = assigns), do: track(assigns)

  def choice_cards(assigns) do
    assigns =
      assigns
      |> choices()
      |> then(&defaults(&1, class: ["grid grid-cols-1 gap-[9px]", cards_across(&1.options)]))

    ~H"""
    <div
      id={@id}
      role="radiogroup"
      aria-labelledby={@label_id}
      data-role="gervaz-choice-cards"
      class={@class}
    >
      <Pieces.picture_card
        :for={{option, index} <- Enum.with_index(@options)}
        id={"#{@id}-#{index}"}
        name={@name}
        value={option.value}
        checked={to_string(option.value) == to_string(@value)}
        disabled={@disabled or option[:disabled] == true}
        label={option.label}
        note={option[:description]}
        icon={option[:icon]}
        image={option[:image]}
        badge={option[:badge]}
      />
    </div>
    """
  end

  defp cards_across([_one, _two]), do: "sm:grid-cols-2"
  defp cards_across(_options), do: "sm:grid-cols-3"

  @doc "One choice of a few short words, on one grey track with the chosen one raised."
  def segmented_control(assigns), do: track(assigns)

  defp track(assigns) do
    assigns = choices(assigns)

    ~H"""
    <div
      id={@id}
      role="radiogroup"
      aria-labelledby={@label_id}
      data-role="gervaz-segmented-control"
      class="flex w-fit max-w-full gap-[3px] overflow-x-auto rounded-[11px] border border-[#ecebe6] bg-[#f6f5f2] p-[3px] [scrollbar-width:none] [&::-webkit-scrollbar]:hidden"
    >
      <label
        :for={{option, index} <- Enum.with_index(@options)}
        data-value={option.value}
        title={option[:description]}
        class={[
          "relative flex h-8 flex-none items-center rounded-[8px] px-3 text-[12px] font-bold whitespace-nowrap text-[#5c5a54] transition-[background] duration-150 max-[640px]:h-10",
          "has-checked:bg-white has-checked:text-[#17161a] has-checked:shadow-[0_1px_2px_rgba(30,28,24,0.08)] has-focus-visible:outline-2 has-focus-visible:outline-[#5b57d6]",
          if(@disabled or option[:disabled] == true,
            do: "cursor-not-allowed opacity-60",
            else: "cursor-pointer"
          )
        ]}
      >
        <input
          type="radio"
          id={"#{@id}-#{index}"}
          name={@name}
          value={option.value}
          checked={to_string(option.value) == to_string(@value)}
          disabled={@disabled or option[:disabled] == true}
          class="absolute inset-0 m-0 size-full cursor-pointer appearance-none rounded-[8px] opacity-0 disabled:cursor-not-allowed"
        />
        {option.label}
      </label>
    </div>
    """
  end

  defp choices(assigns),
    do: defaults(assigns, value: nil, options: [], id: nil, label_id: nil, disabled: false)

  @doc """
  A box of a `:multi_select` (its name ends in `[]`) as the design's chip, and the tick of a row (`look: :tick`),
  whose label has an `id` too: LiveView keys the root of a component by a number of its own, so without one the
  label is made anew as the row is drawn again, and the keyboard falls off the tick. A single box is the stock one.
  """
  def checkbox(%{look: :tick} = assigns) do
    ~H"""
    <label id={@id <> "-label"} class="flex items-center">
      <input
        type="checkbox"
        id={@id}
        name={@name}
        value={@value}
        checked={@checked}
        class={@class}
        phx-click={assigns[:"phx-click"]}
        phx-target={assigns[:"phx-target"]}
        phx-value-id={assigns[:"phx-value-id"]}
      />
      <span>{@label}</span>
    </label>
    """
  end

  def checkbox(%{name: name} = assigns) when is_binary(name) do
    if String.ends_with?(name, "[]"), do: tick_chip(assigns), else: super(assigns)
  end

  def checkbox(assigns), do: super(assigns)

  defp tick_chip(assigns) do
    assigns = defaults(assigns, id: nil, checked: false, disabled: false)

    ~H"""
    <label class={[
      "relative inline-flex items-center rounded-[9px] border border-[#e2e0d9] bg-white px-[11px] py-1.5 text-[12px] leading-[1.45] font-bold text-[#3a382f] transition-colors max-[640px]:min-h-10",
      "has-checked:border-[#5b57d6] has-checked:bg-[#f2f1fc] has-checked:text-[#4f4bcc] has-focus-visible:outline-2 has-focus-visible:outline-offset-1 has-focus-visible:outline-[#5b57d6]",
      if(@disabled, do: "cursor-not-allowed opacity-60", else: "cursor-pointer hover:bg-[#faf9f6]")
    ]}>
      <input
        type="checkbox"
        id={@id}
        name={@name}
        value={@value}
        checked={@checked}
        disabled={@disabled}
        class="peer absolute inset-0 m-0 size-full cursor-pointer appearance-none rounded-[9px] opacity-0 disabled:cursor-not-allowed"
      />
      <span aria-hidden="true" class="hidden pe-1 peer-checked:inline">✓</span>{@label}
    </label>
    """
  end

  @doc "The tabs of a `:tabs` form in the design's type; the window draws the line under them. Steps are the stock ones."
  def step_indicator(%{tabs: true} = assigns) do
    assigns
    |> defaults(
      class:
        "flex gap-1 overflow-x-auto max-[640px]:pe-6 max-[640px]:[mask-image:linear-gradient(to_right,#000_calc(100%-24px),transparent)]",
      tab_class: [
        "inline-flex flex-none items-center gap-1.5 border-b-2 px-3 pt-[9px] pb-[10px] text-[12.5px] leading-[17px] font-semibold transition-colors max-[640px]:min-h-11",
        "aria-selected:font-extrabold aria-selected:text-[#17161a] aria-[selected=false]:text-[#6f6d68] aria-[selected=false]:hover:text-[#1b1a18]"
      ]
    )
    |> super()
  end

  def step_indicator(assigns), do: super(assigns)

  @doc "A `:neutral` notice is the design's grey line of help. Other notices are the stock ones."
  def alert(%{type: :neutral} = assigns),
    do: assigns |> assign(:class, assigns[:class] || "not-first:mt-3.5") |> Pieces.info()

  def alert(assigns), do: super(assigns)

  @doc "A table that shows nothing, with a design icon in its tile. A heroicon goes to the stock piece."
  def empty_state(%{icon: icon} = assigns) when is_binary(icon) do
    case Icons.path(icon) do
      nil -> super(assigns)
      _path -> design_empty(assigns)
    end
  end

  def empty_state(assigns), do: super(assigns)

  defp design_empty(assigns) do
    assigns =
      defaults(assigns,
        message: nil,
        note: nil,
        action_label: nil,
        action_path: nil,
        action_icon: nil,
        action_click: nil
      )

    ~H"""
    <div
      data-testid="table-empty"
      class="flex flex-col items-center justify-center gap-2 px-4 py-14 text-center"
    >
      <span class="grid size-11 place-items-center rounded-[13px] bg-[#f2f1ec] text-[#5c5a54]">
        <Pieces.glyph name={@icon} size={20} />
      </span>
      <div class={[space_font(), "text-[16px] font-semibold text-[#17161a]"]}>{@message}</div>
      <p :if={@note} class="m-0 max-w-[440px] text-[12px] font-medium text-[#6f6d68]">{@note}</p>
      <button
        :if={@action_click && @action_label}
        type="button"
        phx-click={@action_click}
        class={look_class(:main)}
      >
        <.icon :if={@action_icon} name={@action_icon} class="size-4" /> {@action_label}
      </button>
      <.link
        :if={is_nil(@action_click) && @action_path && @action_label}
        navigate={@action_path}
        class={look_class(:main)}
      >
        <.icon :if={@action_icon} name={@action_icon} class="size-4" /> {@action_label}
      </.link>
    </div>
    """
  end

  @doc """
  A question with nothing to type as the design's confirm: 440px wide, its words, then Cancel and a button in
  the colour of its `tone`. It keeps the stock one's focus, Escape and backdrop. A question that asks for a
  word to type is the stock one.
  """
  def question(%{answer: answer} = assigns) when is_binary(answer), do: super(assigns)

  def question(assigns) do
    assigns =
      assigns
      |> defaults(tone: :danger, body: nil, target: nil)
      |> then(
        &assign(&1,
          confirm_label: &1[:confirm_label] || dgettext("mishka_gervaz", "Confirm"),
          loading_label: &1[:loading_label] || dgettext("mishka_gervaz", "Working…"),
          cancel_label: &1[:cancel_label] || dgettext("mishka_gervaz", "Cancel")
        )
      )

    ~H"""
    <div
      id={@id}
      data-role="gervaz-question"
      data-tone={@tone}
      phx-hook="MishkaGervaz.UIAdapters.Tailwind.QuestionFocus"
      data-focus={"#" <> @id <> "-focus"}
      phx-window-keydown={@on_cancel}
      phx-key="escape"
      phx-target={@target}
      class="fixed inset-0 z-[60] flex items-center justify-center px-6 py-8 max-[640px]:items-end max-[640px]:p-0"
    >
      <div
        id={@id <> "-backdrop"}
        aria-hidden="true"
        phx-click={@on_cancel}
        phx-target={@target}
        class="absolute inset-0 bg-[rgba(23,22,26,0.42)]"
      />
      <form
        id={@id <> "-dialog"}
        role="alertdialog"
        aria-modal="true"
        aria-labelledby={@id <> "-title"}
        aria-describedby={@body && @id <> "-body"}
        phx-submit={@on_confirm}
        phx-target={@target}
        class="relative w-[440px] max-w-full rounded-[18px] bg-white px-[22px] pt-[22px] pb-[18px] shadow-[0_30px_80px_rgba(23,22,26,0.32)] max-[640px]:w-full max-[640px]:rounded-b-none"
      >
        <.focus_wrap id={@id <> "-focus"}>
          <h2
            id={@id <> "-title"}
            class={[
              space_font(),
              "m-0 text-[17px] leading-[1.45] font-semibold text-[#17161a] [overflow-wrap:anywhere]"
            ]}
          >
            {@title}
          </h2>
          <p
            :if={@body}
            id={@id <> "-body"}
            class="m-0 mt-[7px] text-[12.5px] leading-[1.6] font-medium text-[#5c5a54] [overflow-wrap:anywhere]"
          >
            {@body}
          </p>
          <div class="mt-[18px] flex justify-end gap-2 max-[640px]:flex-col-reverse max-[640px]:*:h-12">
            <button
              type="button"
              data-role="gervaz-question-cancel"
              phx-click={@on_cancel}
              phx-target={@target}
              class={[look_class(:plain), "h-10!"]}
            >
              {@cancel_label}
            </button>
            <button
              type="submit"
              data-role="gervaz-question-confirm"
              phx-disable-with={@loading_label}
              class={look_class(if(@tone in [:danger, :warn], do: :danger, else: :main))}
            >
              {@confirm_label}
            </button>
          </div>
        </.focus_wrap>
      </form>
    </div>
    """
  end
end
