# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.UIAdapter.Pieces do
  @moduledoc """
  The pieces the Commerce design has and mishka_gervaz's adapter has not: `MishkaCommerceWeb.UIAdapter`
  names each in its `pieces` and hands the call here. A table template, a form template, a field type or
  a component calls them on the adapter, by name:

      <UIAdapter.pill tone={:ok} label={gettext("Paid")} />

  or, where the adapter is the form's own, `<.dynamic_component module={@module} function={:pill} ... />`.

  Every piece takes plain assigns with the defaults its doc names. The colours follow the admin's light and
  dark theme by themselves: the CMS turns the whole page dark, so no piece names a dark colour.

  | Piece | Draws |
  |---|---|
  | `glyph/1` | a design icon |
  | `pill/1`, `chip/1` | a state with its dot, a small fact |
  | `filter_chip/1` | a filter that is set, with its remove button |
  | `tab_strip/1` | tabs with counts, over a list |
  | `toggle_row/1` | a switch with its words and note, in a card of switches |
  | `money_input/1` | an amount with its currency |
  | `cell_input/1` | a small box in a row of boxes: a cell of a grid, the next value of a list |
  | `secret_input/1` | a key or password, never shown again |
  | `tick_card/1` | a choice of many as a card with a tick box |
  | `picture_card/1` | a choice of one with a picture or an icon |
  | `drawer_foot/1` | the note and the buttons under a window or a drawer |
  | `add_row/1`, `remove_row/1` | the buttons of a list of rows |
  | `facts/1` | words and their values, one line each |
  | `info/1` | a line of help on the warm grey |
  | `section_title/1` | a heading between the fields of a form |
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.UIAdapter.Icons

  @tones %{
    ok: {"bg-[#edf7f1] text-[#177a53]", "bg-[#1f9d6b]"},
    warn: {"bg-[#fdf3dc] text-[#8a5a00]", "bg-[#e0a23a]"},
    danger: {"bg-[#fbeef1] text-[#a23a52]", "bg-[#c8546d]"},
    info: {"bg-[#f2f1fc] text-[#4f4bcc]", "bg-[#6d69e6]"},
    mute: {"bg-[#f2f1ec] text-[#5c5a54]", "bg-[#a8a5a0]"}
  }

  @field "w-full rounded-[11px] border border-[#e2e0d9] bg-white text-[13px] text-[#17161a] outline-none transition-shadow placeholder:text-[#a8a5a0] focus:border-[#8b87ea] focus:shadow-[0_0_0_3px_rgba(109,105,230,0.16)] disabled:cursor-not-allowed disabled:bg-[#f7f6f3] disabled:text-[#6f6d68] [&:is(input,textarea):read-only]:bg-[#f7f6f3]"
  @focus "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#5b57d6]"

  @typedoc "A tone of the design: a good state, one to look at, a bad one, an active one, a quiet one."
  @type tone :: :ok | :warn | :danger | :info | :mute

  @doc "The classes of a box of the design's form: white, 11px corners, an indigo ring while it is typed in."
  @spec field_class() :: String.t()
  def field_class, do: @field

  @doc "The design's heading type."
  @spec space_font() :: String.t()
  def space_font, do: "font-['Space_Grotesk',sans-serif]"

  @doc "The design's type for digits, codes and keys."
  @spec mono_font() :: String.t()
  def mono_font, do: "font-['JetBrains_Mono',ui-monospace,monospace] tabular-nums"

  @doc """
  The text `box` drawn of `assigns`, and under it how much it takes once its value fills its `maxlength`.
  """
  @spec with_limit(Phoenix.LiveView.Rendered.t(), map()) :: Phoenix.LiveView.Rendered.t()
  def with_limit(box, assigns) do
    assigns = assign(assigns, box: box, full: full(assigns))

    ~H"""
    {@box}
    <p
      :if={@full}
      role="status"
      class="m-0 text-[11.5px] leading-[1.45] font-semibold text-[#8a5a00]"
      data-role="commerce-field-full"
    >
      {gettext(
        ".input {$count :number}\n.match $count\none {{That is all it takes: up to {$count} character.}}\n* {{That is all it takes: up to {$count} characters.}}",
        count: @full
      )}
    </p>
    """
  end

  defp full(%{maxlength: max, value: "" <> value}) when is_integer(max),
    do: if(String.length(value) >= max, do: max)

  defp full(_no_limit), do: nil

  @doc "The ground and ink classes of a tone, and the class of its dot. An unknown tone is the quiet one."
  @spec tone(tone() | nil) :: {String.t(), String.t()}
  def tone(tone), do: Map.get(@tones, tone, @tones.mute)

  @doc "The dataset, `phx-*` and form attributes a piece is called with, to put on its element."
  @spec passed(map()) :: map()
  def passed(assigns) do
    for {key, value} <- assigns,
        is_atom(key),
        name = Atom.to_string(key),
        String.starts_with?(name, ["phx-", "data-"]) or key == :disabled,
        into: %{},
        do: {key, value}
  end

  @doc "`assigns` with each of `defaults` it does not hold."
  @spec defaults(map(), keyword()) :: map()
  def defaults(assigns, defaults) do
    Enum.reduce(defaults, assigns, fn {key, value}, acc ->
      assign_new(acc, key, fn -> value end)
    end)
  end

  @doc "A design icon by `name`, `size` pixels (16) in the current colour. Draws nothing for another name."
  def glyph(assigns) do
    assigns =
      assigns
      |> defaults(size: 16, stroke: "1.7", class: nil)
      |> assign(:path, Icons.path(assigns.name))

    ~H"""
    <svg
      :if={@path}
      width={@size}
      height={@size}
      viewBox="0 0 24 24"
      aria-hidden="true"
      fill="none"
      stroke="currentColor"
      stroke-width={@stroke}
      stroke-linecap="round"
      stroke-linejoin="round"
      class={["flex-none", @class]}
    >
      <path d={@path} />
    </svg>
    """
  end

  @doc """
  A record's state: its `label` on the ground of its `tone`, after a dot. The word says the state, so the
  colour is never alone. `dot: false` leaves the dot out.
  """
  def pill(assigns) do
    {ground, dot_class} = tone(assigns[:tone])

    assigns =
      assigns
      |> defaults(dot: true, class: nil, title: nil)
      |> assign(ground: ground, dot_class: dot_class, passed: passed(assigns))

    ~H"""
    <span
      data-role="commerce-pill"
      title={@title}
      class={[
        "inline-flex flex-none items-center gap-1.5 rounded-[20px] px-[11px] py-1 text-[10.5px] leading-[1.45] font-bold whitespace-nowrap",
        @ground,
        @class
      ]}
      {@passed}
    >
      <span :if={@dot} aria-hidden="true" class={["size-1.5 flex-none rounded-full", @dot_class]} />
      {@label}
    </span>
    """
  end

  @doc "A small fact beside a name: `label` on the quiet grey, or on its `tone`, after an `icon` if it has one."
  def chip(assigns) do
    {ground, _dot} = tone(assigns[:tone])

    assigns =
      assigns
      |> defaults(icon: nil, class: nil, title: nil)
      |> assign(ground: ground, passed: passed(assigns))

    ~H"""
    <span
      data-role="commerce-chip"
      title={@title}
      class={[
        "inline-flex flex-none items-center gap-[5px] rounded-[7px] px-2 py-[3px] text-[11px] leading-[1.45] font-semibold whitespace-nowrap",
        @ground,
        @class
      ]}
      {@passed}
    >
      <.glyph :if={@icon} name={@icon} size={12} />
      {@label}
    </span>
    """
  end

  @doc """
  A filter that is set, as a chip: `label` ("Payment"), its `value` ("Paid") and a button that takes it
  off, which carries every `phx-*` and `data-*` it is called with. Without a `phx-click` it has no button.
  """
  def filter_chip(assigns) do
    assigns = assigns |> defaults(label: nil, class: nil) |> assign(:passed, passed(assigns))

    ~H"""
    <span
      data-role="commerce-filter-chip"
      class={[
        "inline-flex h-7 flex-none items-center gap-1.5 rounded-[9px] border border-[#dcdaf7] bg-[#f7f6ff] ps-2.5 pe-1 text-[12px] font-semibold text-[#3a382f]",
        @class
      ]}
    >
      <span :if={@label} class="text-[#6f6d68]">{@label}</span>
      <span class="max-w-[220px] truncate text-[#4f4bcc]">{@value}</span>
      <button
        :if={is_map_key(@passed, :"phx-click")}
        type="button"
        aria-label={gettext("Remove the filter {$name}", name: @label || @value)}
        class={[
          "grid size-5 flex-none cursor-pointer place-items-center rounded-[6px] text-[#6f6d68] hover:bg-[#e9e7fb] hover:text-[#4f4bcc]",
          focus()
        ]}
        {@passed}
      >
        <.glyph name="x" size={11} stroke="2" />
      </button>
    </span>
    """
  end

  @doc """
  The tabs over a list, each with how many rows it holds. `tabs` are maps of `:value`, `:label`, and
  optionally `:count` and `:tone` (of the count; the chosen tab's is indigo). A press sends `event` to
  `target` with the tab's value under `param` (`"tab"`). `label` names the strip for a screen reader. On a
  phone the strip scrolls sideways.
  """
  def tab_strip(assigns) do
    assigns = defaults(assigns, target: nil, param: "tab", id: nil, class: nil, testid: nil)

    ~H"""
    <div
      id={@id}
      role="tablist"
      aria-label={@label}
      data-role="commerce-tab-strip"
      class={[
        "flex gap-0.5 overflow-x-auto border-b border-[#ecebe6] [scrollbar-width:none] [&::-webkit-scrollbar]:hidden",
        @class
      ]}
    >
      <button
        :for={tab <- @tabs}
        type="button"
        role="tab"
        aria-selected={to_string(to_string(tab.value) == to_string(@value))}
        data-testid={@testid && "#{@testid}-#{tab.value}"}
        phx-click={@event}
        phx-target={@target}
        {%{"phx-value-#{@param}" => tab.value}}
        class={[
          "group/tab -mb-px inline-flex flex-none cursor-pointer items-center gap-[7px] border-b-2 border-transparent px-3 py-2.5 text-[12.5px] leading-[1.4] font-semibold whitespace-nowrap text-[#6f6d68] transition-colors hover:text-[#17161a] max-[640px]:min-h-11",
          "aria-selected:border-[#5b57d6] aria-selected:font-extrabold aria-selected:text-[#17161a] focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-[#5b57d6]"
        ]}
      >
        {tab.label}
        <span
          :if={tab[:count]}
          class={[
            "rounded-[20px] px-[7px] text-[10.5px] leading-[1.6] font-extrabold tabular-nums group-aria-selected/tab:bg-[#f2f1fc] group-aria-selected/tab:text-[#4f4bcc]",
            elem(tone(tab[:tone]), 0)
          ]}
        >
          {tab.count}
        </span>
      </button>
    </div>
    """
  end

  @doc """
  One switch in a card of switches: the switch, its `label` and its `note` under it. It posts `true` or
  `false` under `name`. With no `name` it belongs to no form, and a press sends the `phx-*` it is called
  with, as a switch in a row of a table does.
  """
  def toggle_row(assigns) do
    assigns =
      assigns
      |> defaults(
        id: nil,
        name: nil,
        checked: false,
        disabled: false,
        note: nil,
        class: nil,
        passed: Map.delete(passed(assigns), :disabled)
      )

    ~H"""
    <label class={[
      "relative isolate flex w-full items-start gap-3 py-0.5 text-start max-[640px]:min-h-11 max-[640px]:py-2.5",
      if(@disabled, do: "cursor-not-allowed opacity-60", else: "cursor-pointer"),
      @class
    ]}>
      <input :if={@name} type="hidden" name={@name} value="false" disabled={@disabled} />
      <input
        type="checkbox"
        id={@id}
        name={@name}
        value="true"
        checked={@checked}
        disabled={@disabled}
        role="switch"
        aria-checked={to_string(@checked == true)}
        class="peer absolute inset-0 z-[1] m-0 size-full cursor-pointer appearance-none rounded-[9px] opacity-0 disabled:cursor-not-allowed"
        {@passed}
      />
      <.switch_track class="mt-px" />
      <span class="min-w-0 flex-auto">
        <span class="block text-[12.5px] leading-[1.45] font-bold text-[#17161a]">{@label}</span>
        <span
          :if={@note}
          data-role="gervaz-toggle-note"
          class="block text-[11.5px] leading-[1.45] font-medium text-[#6f6d68]"
        >
          {@note}
        </span>
      </span>
    </label>
    """
  end

  @doc "The drawn track and knob of a switch. It follows the unseen checkbox before it, a `peer`."
  def switch_track(assigns) do
    assigns = defaults(assigns, class: nil)

    ~H"""
    <span
      aria-hidden="true"
      class={[
        "relative h-[22px] w-[38px] flex-none rounded-[11px] bg-[#d6d3cb] transition-colors peer-checked:bg-[#5b57d6] peer-focus-visible:ring-2 peer-focus-visible:ring-[#5b57d6] peer-focus-visible:ring-offset-2 peer-checked:[&>span]:start-[18px]",
        @class
      ]}
    >
      <span class="absolute top-0.5 start-0.5 size-[18px] rounded-full bg-white shadow-[0_1px_2px_rgba(0,0,0,0.2)] transition-[inset-inline-start] duration-150" />
    </span>
    """
  end

  @doc """
  An amount of money: the box and, beside it, the `currency` it is in. `value` is the text to show, as a
  person writes it. On a phone the keyboard is the one with digits. The digits run left to right in every
  language.
  """
  def money_input(assigns) do
    assigns =
      defaults(assigns,
        id: nil,
        placeholder: nil,
        disabled: false,
        required: false,
        label: nil,
        described_by: nil,
        phx_debounce: 300,
        class: nil
      )

    ~H"""
    <span class={["flex items-center gap-2", @class]} data-role="commerce-money-input">
      <input
        type="text"
        id={@id}
        name={@name}
        value={@value}
        placeholder={@placeholder}
        disabled={@disabled}
        required={@required}
        inputmode="decimal"
        autocomplete="off"
        dir="ltr"
        aria-label={@label}
        aria-describedby={
          [@id && @id <> "-currency", @described_by] |> Enum.filter(& &1) |> Enum.join(" ")
        }
        phx-debounce={@phx_debounce}
        class={[field_class(), "h-[42px] min-w-0 flex-auto px-[13px]", mono_font()]}
      />
      <span id={@id && @id <> "-currency"} class="flex-none text-xs font-semibold text-[#6f6d68]">
        {@currency}
      </span>
    </span>
    """
  end

  @doc """
  A small box in a row of boxes, such as a cell of a grid. `label` is read by a screen reader, since the box has no words of
  its own beside it. `digits: true` sets its text in the type for digits, left to right, and `mode` is the phone's keyboard.
  `wrong` marks it as one that needs another look, `described_by` the id of the sentence that says why.

  With a `form` the box belongs to that form, wherever it stands on the page: Enter in it sends that one and not the form
  around it.
  """
  def cell_input(assigns) do
    assigns =
      assigns
      |> defaults(
        id: nil,
        name: nil,
        value: nil,
        placeholder: nil,
        form: nil,
        mode: nil,
        digits: false,
        wrong: false,
        described_by: nil,
        maxlength: nil,
        phx_debounce: 300,
        class: "w-full"
      )
      |> assign(:passed, passed(assigns))

    ~H"""
    <input
      type="text"
      id={@id}
      name={@name}
      form={@form}
      value={@value}
      placeholder={@placeholder}
      maxlength={@maxlength}
      inputmode={@mode}
      autocomplete="off"
      dir={if @digits, do: "ltr", else: "auto"}
      aria-label={@label}
      title={@label}
      aria-invalid={@wrong && "true"}
      aria-describedby={@described_by}
      phx-debounce={@phx_debounce}
      class={[
        field_class(),
        "h-[34px] min-w-0 rounded-[9px]! px-[9px] text-[12px]! font-semibold max-[640px]:h-11",
        @digits && mono_font(),
        @wrong && "border-[#d98a9a]!",
        @class
      ]}
      {@passed}
    />
    """
  end

  @doc """
  A key or a password, which this draws and never writes. Whatever `value` a caller hands is not looked at: a
  stored secret, or one just typed, is in no part of the page the server sends.

  What is typed stays in the box in the browser alone, through an error or a change elsewhere in the form
  (`phx-update="ignore"`), and a new `round` draws the box anew and empty. `kept` says the record holds one
  already: `true`, up to four last characters its owner calls safe to show, or `:unreadable` when it must be
  typed again. An empty box then keeps it.
  """
  def secret_input(assigns) do
    assigns =
      defaults(assigns,
        id: nil,
        kept: false,
        round: 0,
        disabled: false,
        required: false,
        placeholder: nil,
        phx_debounce: 300,
        described_by: nil
      )

    ~H"""
    <span class="relative block" data-role="commerce-secret-input">
      <span id={@id && "#{@id}-box-#{@round}"} phx-update={@id && "ignore"} class="block">
        <input
          type="password"
          id={@id}
          name={@name}
          placeholder={(@kept && "••••••••••••") || @placeholder}
          disabled={@disabled}
          required={@required and !@kept}
          autocomplete="new-password"
          spellcheck="false"
          dir="ltr"
          aria-describedby={
            [@id && @id <> "-kept", @described_by] |> Enum.filter(& &1) |> Enum.join(" ")
          }
          phx-debounce={@phx_debounce}
          class={[
            field_class(),
            "h-[42px] ps-[13px]",
            if(@kept == :unreadable, do: "pe-[212px]", else: "pe-[150px]"),
            mono_font()
          ]}
        />
      </span>
      <span
        id={@id && @id <> "-kept"}
        class="pointer-events-none absolute end-[9px] top-[11px] inline-flex items-center gap-1 rounded-[7px] bg-[#f2f1ec] px-2 py-[3px] text-[10.5px] leading-[1.35] font-bold text-[#5c5a54]"
      >
        <.glyph name="lock" size={11} />
        {kept_words(@kept)}
      </span>
    </span>
    """
  end

  @doc "What makes the box of a secret a new one: the form started over, or its record was saved."
  @spec round(map()) :: String.t()
  def round(%{form: %{data: %_resource{} = record}} = state) do
    saved = Map.get(record, :updated_at) || Map.get(record, :version)
    "#{Map.get(state, :opened) || 0}-#{:erlang.phash2(saved)}"
  end

  def round(state), do: to_string(Map.get(state, :opened) || 0)

  defp kept_words(hint) when is_binary(hint) and hint != "",
    do: gettext("Saved, ends in {$last}", last: String.slice(hint, -4, 4))

  defp kept_words(:unreadable), do: gettext("Cannot be read, type it again")
  defp kept_words(true), do: gettext("Saved, not shown")
  defp kept_words(_none), do: gettext("Sealed when saved")

  @doc "A value a form posts that nobody sees, such as the empty one that lets a list be emptied."
  def hidden_input(assigns) do
    ~H"""
    <input type="hidden" name={@name} value={@value} />
    """
  end

  @doc """
  One choice of many as a card with a tick box: its `label` and a `note` under it. It posts `value` under
  `name` while it is ticked. `search` is the text a search box beside the cards finds it by.
  """
  def tick_card(assigns) do
    assigns = defaults(assigns, id: nil, checked: false, disabled: false, note: nil, search: nil)

    ~H"""
    <label
      data-role="commerce-tick-card"
      data-search={@search}
      title={@label}
      class={[
        "relative flex min-w-0 items-center gap-[9px] rounded-[10px] border border-[#ecebe6] bg-white px-2.5 py-2 text-start transition-colors",
        "has-checked:border-[#cfccf5] has-checked:bg-[#f7f6ff] has-focus-visible:outline-2 has-focus-visible:outline-offset-1 has-focus-visible:outline-[#5b57d6]",
        if(@disabled, do: "cursor-not-allowed opacity-60", else: "cursor-pointer hover:bg-[#faf9f6]")
      ]}
    >
      <input
        type="checkbox"
        id={@id}
        name={@name}
        value={@value}
        checked={@checked}
        disabled={@disabled}
        class="peer absolute inset-0 m-0 size-full cursor-pointer appearance-none rounded-[10px] opacity-0 disabled:cursor-not-allowed"
      />
      <span
        aria-hidden="true"
        class="grid size-[18px] flex-none place-items-center rounded-[6px] border-[1.5px] border-[#cfccc4] bg-white text-white peer-checked:border-[#5b57d6] peer-checked:bg-[#5b57d6]"
      >
        <.glyph name="check" size={11} stroke="3" />
      </span>
      <span class="min-w-0 flex-auto">
        <span class="block truncate text-[12px] leading-[1.45] font-bold text-[#17161a]">{@label}</span>
        <span
          :if={@note}
          class="block truncate text-[10.5px] leading-[1.45] font-medium text-[#6f6d68]"
        >
          {@note}
        </span>
      </span>
    </label>
    """
  end

  @doc """
  One choice of one with a picture: the `image` (its address) or a design `icon` in a tile, the `label`,
  the `note` under it and a small `badge`. It posts `value` under `name` as a radio does.
  """
  def picture_card(assigns) do
    assigns =
      defaults(assigns,
        id: nil,
        checked: false,
        disabled: false,
        note: nil,
        image: nil,
        icon: nil,
        badge: nil
      )

    ~H"""
    <label
      data-role="commerce-picture-card"
      data-value={@value}
      class={[
        "relative isolate flex min-w-0 items-start gap-[11px] rounded-[13px] border border-[#e2e0d9] bg-white px-3 py-[11px] text-start transition-colors",
        "has-checked:border-[#5b57d6] has-checked:bg-[#faf9ff] has-focus-visible:outline-2 has-focus-visible:outline-offset-1 has-focus-visible:outline-[#5b57d6]",
        if(@disabled, do: "cursor-not-allowed opacity-60", else: "cursor-pointer hover:bg-[#faf9f6]")
      ]}
    >
      <input
        type="radio"
        id={@id}
        name={@name}
        value={@value}
        checked={@checked}
        disabled={@disabled}
        class="peer absolute inset-0 z-[1] m-0 size-full cursor-pointer appearance-none rounded-[13px] opacity-0 disabled:cursor-not-allowed"
      />
      <img
        :if={@image}
        src={@image}
        alt=""
        loading="lazy"
        class="size-9 flex-none rounded-[10px] bg-[#f2f1ec] object-cover"
      />
      <span
        :if={!@image && @icon}
        aria-hidden="true"
        class="grid size-9 flex-none place-items-center rounded-[10px] bg-[#f2f1ec] text-[#5c5a54] peer-checked:bg-[#eceafb] peer-checked:text-[#4f4bcc]"
      >
        <.glyph name={@icon} size={17} />
      </span>
      <span class="min-w-0 flex-auto">
        <span class="flex flex-wrap items-center gap-1.5 text-[12.5px] leading-[1.4] font-bold text-[#17161a]">
          {@label}<.chip :if={@badge} label={@badge} />
        </span>
        <span
          :if={@note}
          data-role="gervaz-choice-description"
          class="mt-0.5 block text-[11.5px] leading-[1.45] font-medium text-[#6f6d68]"
        >
          {@note}
        </span>
      </span>
      <span
        aria-hidden="true"
        class="mt-px box-border size-4 flex-none rounded-full border-2 border-[#cfcdc6] bg-white transition-[border] peer-checked:border-[5px] peer-checked:border-[#5b57d6]"
      />
    </label>
    """
  end

  @doc """
  The foot of a window or a drawer: a `note` at its start, then its `inner_block`, the buttons, at its end.
  Under a thumb (a phone) the note is above and the buttons share the row.
  """
  def drawer_foot(assigns) do
    assigns = defaults(assigns, note: nil, class: nil)

    ~H"""
    <div
      data-role="commerce-drawer-foot"
      class={[
        "flex w-full flex-wrap items-center justify-end gap-2.5 max-[640px]:[&>button]:min-h-11 max-[640px]:[&>button]:flex-1",
        @class
      ]}
    >
      <span
        :if={@note}
        class="me-auto min-w-0 text-[11.5px] leading-[1.45] font-medium text-[#6f6d68] max-[640px]:basis-full"
      >
        {@note}
      </span>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc "The dashed button that adds a row to a list. It carries the `phx-*` it is called with."
  def add_row(assigns) do
    assigns = assign(assigns, :passed, passed(assigns))

    ~H"""
    <button
      type="button"
      data-role="commerce-add-row"
      class={[
        "inline-flex h-8 cursor-pointer items-center gap-1.5 rounded-[9px] border border-dashed border-[#c9c6f2] bg-[#faf9ff] px-3 text-[12px] font-bold text-[#4f4bcc] transition-colors hover:bg-[#f2f1fc] disabled:cursor-not-allowed disabled:opacity-50 max-[640px]:h-11",
        focus()
      ]}
      {@passed}
    >
      <.glyph name="plus" size={12} stroke="2" />
      {@label}
    </button>
    """
  end

  @doc "An action of a row's menu, with its icon, and under its `label` a `note` that says what it does."
  def menu_item(assigns) do
    assigns = assign(assigns, :passed, passed(assigns))

    ~H"""
    <button type="button" class="flex h-auto! cursor-pointer items-start! py-2 text-start" {@passed}>
      <.glyph name={@icon} size={14} class="mt-0.5 flex-none" />
      <span class="min-w-0">
        <span class="lbl block">{@label}</span>
        <span class="block text-[11px] leading-[1.35] font-medium whitespace-normal text-[#6f6d68]">
          {@note}
        </span>
      </span>
    </button>
    """
  end

  @doc "The square button that takes a row off a list. `label` is read by a screen reader: which row."
  def remove_row(assigns) do
    assigns = assign(assigns, :passed, passed(assigns))

    ~H"""
    <button
      type="button"
      data-role="commerce-remove-row"
      aria-label={@label}
      title={@label}
      class={[
        "grid h-[42px] w-[34px] flex-none cursor-pointer place-items-center rounded-[10px] border border-[#ecebe6] bg-white text-[#6f6d68] transition-colors hover:border-[#f0d5dc] hover:bg-[#fbeef1] hover:text-[#a23a52] disabled:cursor-not-allowed disabled:opacity-50 max-[640px]:w-11",
        focus()
      ]}
      {@passed}
    >
      <.glyph name="x" size={13} stroke="2" />
    </button>
    """
  end

  @doc """
  Words and their values, one line each: `rows` are maps of `:label`, `:value`, and optionally `:key` (its
  `data-testid`, after `testid`), `:mono` and `:empty` (nothing is set, so the value is written in grey).
  """
  def facts(assigns) do
    assigns = defaults(assigns, testid: nil, class: nil)

    ~H"""
    <dl data-role="commerce-facts" class={["m-0", @class]}>
      <div
        :for={row <- @rows}
        class="flex items-baseline justify-between gap-3.5 border-b border-[#f0efea] py-2 last:border-b-0"
      >
        <dt class="flex-none text-[12px] font-medium text-[#6f6d68]">{row.label}</dt>
        <dd
          data-testid={@testid && row[:key] && "#{@testid}-#{row.key}"}
          class={[
            "m-0 min-w-0 text-end text-[12.5px] font-bold break-words whitespace-pre-line",
            (row[:empty] && "text-[#6f6d68]") || "text-[#17161a]",
            row[:mono] && mono_font()
          ]}
          phx-no-format
        >{row.value}</dd>
      </div>
    </dl>
    """
  end

  @doc "A line of help on the warm grey: `content`, or the `inner_block`."
  def info(assigns) do
    assigns = defaults(assigns, content: nil, class: nil, inner_block: [])

    ~H"""
    <div
      data-role="commerce-info"
      class={[
        "rounded-[11px] border border-[#ecebe6] bg-[#f7f6f3] px-3 py-2.5 text-xs leading-[1.55] font-semibold text-[#5c5a54]",
        @class
      ]}
    >
      {@content}{render_slot(@inner_block)}
    </div>
    """
  end

  @doc "A heading between the fields of a form, with a line over it and an optional `note` under it."
  def section_title(assigns) do
    assigns = defaults(assigns, note: nil, class: nil)

    ~H"""
    <div class={["border-t border-[#f0efea] pt-2", @class]}>
      <h3 class={[space_font(), "m-0 text-[14px] leading-[1.45] font-semibold text-[#17161a]"]}>
        {@label}
      </h3>
      <p :if={@note} class="m-0 mt-0.5 text-[11.5px] leading-[1.45] font-medium text-[#6f6d68]">
        {@note}
      </p>
    </div>
    """
  end

  defp focus, do: @focus
end
