# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.StepCards do
  @moduledoc """
  Records that stand in an order of their own, each moved up or down: the steps an order goes through,
  the ways to pay, the products of a collection put together by hand, and the collections of the menu.

  `template_options entry: {module, function}` makes, from a record:

      %{name: "Paid", icon: "card", tone: :ok, note: "Runs 2 workflows", who: "The customer",
        target: "Within 1 hour", waiting: "3 orders", waiting_path: "/…", source: "Core",
        plugin: false, share: 62}

  With `selected?: true` a card of `look: :flow` is drawn as the open one, for a page that shows the step under the cards;
  `quiet?: true` greys its count, and `source_tone` colours where it comes from.

  `head: {module, function}` names the columns of lines a person puts in order, `%{name: _, share: _, rate: _}`. `count:`
  stands at the end of a line, before its arrows.

  A line may also say how well it does, `rate: %{text: "94.2%", tone: :ok, label: "94.2% go through"}`, and be drawn
  quiet with `off?: true`.

  `icons?: true` draws the buttons of a line as their icons, with the words for who listens, and on a phone puts them
  under the words.

  A line of a thing with a picture has `look:` (`MishkaCommerce.Catalogue.Look`), `price:`, `stock:` in the colour of its
  `stock_tone:`, and a `pill:` (`MishkaCommerceWeb.Design.pill/2`).

  Only `name` is needed. `look: :flow` draws the cards beside each other with an arrow between; without it,
  one line each.

  The arrows are there for whom the resource's row action `:move` is (`MishkaCommerceWeb.Templates.Gate`),
  so a step that cannot be moved is one its `visible` says no to:

      action :move do
        type :event
        event "move"
        visible fn step, _state -> not step.fixed end
      end

  A press reaches the page as `{:row_action, "move", %{"list" => table id, "id" => _, "to" => place}}`,
  the place counted from 0; the page keeps the order in its domain and calls
  `MishkaGervaz.Table.Web.Live.reorder/2`. The resource's other row
  actions, such as a switch or Remove, stand at the end. Its resource says `keep_loaded_records true`.
  """

  use MishkaCmsCoreWeb.TableTemplate

  table_template do
    features [:paginate]
  end

  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Templates.{Gate, Parts}
  alias Phoenix.LiveView.JS

  @impl true
  def name, do: :commerce_step_cards

  @impl true
  def label, do: gettext("Order of steps")

  @impl true
  def icon, do: "hero-list-bullet"

  @impl true
  def description, do: gettext("One card a step, moved up or down")

  @impl true
  def render(assigns) do
    table = Parts.prepare(assigns)
    records = Gate.open(assigns.state.loaded_records)

    steps =
      for {record, place} <- Enum.with_index(records) do
        %{
          record: record,
          place: place,
          entry: Parts.entry(table.options, record, assigns.state),
          last?: place == length(records) - 1,
          moves?: Gate.opens?(assigns.static, assigns.state, :move, record)
        }
      end

    assigns =
      assign(assigns,
        table: table,
        steps: steps,
        head: head(table, steps),
        flow?: table.options[:look] == :flow
      )

    ~H"""
    <div id={@static.id}>
      <Parts.list table={@table} surface={false} filters={false}>
        <div
          :if={@head}
          aria-hidden="true"
          class="mb-1.5 flex items-center gap-3 border-y border-[#f0efea] bg-[#faf9f6] py-2 ps-3 pe-2 text-[12px] font-semibold text-[#5c5a54] max-[640px]:hidden"
          data-testid={@table.testid <> "-head"}
        >
          <span class="min-w-0 flex-1 ps-8">{@head.name}</span>
          <span class="w-[110px] flex-none">{@head.share}</span>
          <span class="w-[70px] flex-none">{@head.rate}</span>
          <span class="w-[106px] flex-none"></span>
        </div>
        <ol class={[
          "m-0 list-none p-0",
          (@flow? &&
             "grid grid-cols-[repeat(auto-fill,minmax(196px,1fr))] gap-y-3 max-[640px]:grid-cols-1 max-[640px]:gap-y-0") ||
            "flex flex-col gap-1.5"
        ]}>
          <li
            :for={step <- @steps}
            id={"#{@static.id}-step-#{step.record.id}"}
            class={[
              "min-w-0",
              @flow? && "flex items-center max-[640px]:flex-col",
              @flow? && step.last? && "pe-6 max-[640px]:pe-0"
            ]}
            data-testid={@table.testid <> "-step"}
          >
            <.flow_card :if={@flow?} step={step} table={@table} />
            <.line_card :if={!@flow?} step={step} table={@table} head={@head != nil} />
            <span
              :if={@flow? and not step.last?}
              aria-hidden="true"
              class="flex w-6 flex-none justify-center text-[#a6a49d] max-[640px]:h-5 max-[640px]:rotate-90 rtl:rotate-180"
            >
              <Components.glyph name="chevr" size={14} />
            </span>
          </li>
        </ol>
      </Parts.list>
    </div>
    """
  end

  defp head(%{options: %{head: {module, function}}}, steps) do
    if Enum.any?(steps, & &1.moves?), do: apply(module, function, [])
  end

  defp head(_table, _steps), do: nil

  attr(:step, :map, required: true)
  attr(:table, :map, required: true)

  defp flow_card(assigns) do
    ~H"""
    <div
      aria-current={@step.entry[:selected?] && "true"}
      class={[
        "mk-card relative flex min-w-0 flex-1 flex-col gap-1.5 self-stretch rounded-[14px] border-[1.5px] p-3.5 max-[640px]:w-full",
        (@step.entry[:selected?] && "border-[#5b57d6] bg-[#faf9ff]") || "border-[#ecebe6] bg-white"
      ]}
    >
      <Parts.open_link table={@table} record={@step.record} />
      <div class="flex items-center gap-2">
        <span class={[
          "flex size-[22px] items-center justify-center rounded-full text-[11px] font-extrabold",
          (@step.entry[:selected?] && "bg-[#5b57d6] text-white") || "bg-[#f1f0ec] text-[#5c5a54]"
        ]}>
          {@step.place + 1}
        </span>
        <Components.tile
          :if={@step.entry[:icon]}
          icon={@step.entry.icon}
          tone={@step.entry[:tone] || :info}
          size={28}
        />
        <span class="ms-auto">
          <.moves step={@step} table={@table} flow />
        </span>
      </div>
      <div class="text-sm font-bold text-[#17161a]">{@step.entry.name}</div>
      <div :if={@step.entry[:who]} class="text-[11.5px] font-medium text-[#5c5a54]">
        {@step.entry.who}
      </div>
      <div :if={@step.entry[:target]} class="text-[11px] font-semibold text-[#6f6d68]">
        {@step.entry.target}
      </div>
      <span
        :if={@step.entry[:waiting] && !@step.entry[:waiting_path]}
        class={[
          "text-xs font-extrabold",
          (@step.entry[:quiet?] && "text-[#6f6d68]") || "text-[#4f4bcc]"
        ]}
      >
        {@step.entry.waiting}
      </span>
      <.link
        :if={@step.entry[:waiting] && @step.entry[:waiting_path]}
        navigate={@step.entry[:waiting_path]}
        class="relative z-[1] inline-flex w-fit items-center text-xs font-extrabold text-[#4f4bcc] no-underline max-[640px]:min-h-11 hover:underline"
      >
        {@step.entry.waiting}
      </.link>
      <div class="mt-auto flex flex-wrap items-center gap-1.5 pt-1">
        <Components.pill
          :if={@step.entry[:source_tone]}
          entry={Design.pill(@step.entry.source_tone, @step.entry.source)}
        />
        <Components.chip
          :if={@step.entry[:source] && !@step.entry[:source_tone]}
          plugin={@step.entry[:plugin] == true}
        >
          {@step.entry.source}
        </Components.chip>
        <span :if={@step.entry[:note]} class="text-[11px] font-medium text-[#6f6d68]">
          {@step.entry.note}
        </span>
      </div>
      <Parts.row_buttons :if={@table.actions?} table={@table} record={@step.record} class="" />
    </div>
    """
  end

  @icons "[&_.lbl]:sr-only min-[641px]:[&_button:not([role=switch])]:size-[26px] min-[641px]:[&_button:not([role=switch])]:p-0"

  attr(:step, :map, required: true)
  attr(:table, :map, required: true)
  attr(:head, :boolean, required: true)

  defp line_card(assigns) do
    assigns = assign(assigns, :icons, @icons)

    ~H"""
    <div class={[
      "relative flex items-center rounded-[10px] bg-[#faf9f6] py-1.5 ps-3 pe-2",
      (@step.entry[:icons?] && "gap-2.5") || "gap-3",
      @step.entry[:icons?] && "max-[640px]:flex-wrap max-[640px]:justify-end"
    ]}>
      <Parts.open_link table={@table} record={@step.record} />
      <span class={["w-5 flex-none text-[11px] font-semibold text-[#6f6d68]", Components.mono_font()]}>
        {@step.place + 1}
      </span>
      <Components.tile
        :if={@step.entry[:icon]}
        icon={@step.entry.icon}
        tone={@step.entry[:tone] || :info}
        size={28}
      />
      <Components.swatch
        :if={@step.entry[:look]}
        look={@step.entry.look}
        size={36}
        class={@step.entry[:off?] && "opacity-50 grayscale"}
      />
      <span class={["min-w-0 flex-1", @step.entry[:icons?] && "max-[640px]:min-w-[65%]"]}>
        <span class={[
          "block truncate text-[12.5px] font-bold max-[640px]:whitespace-normal",
          (@step.entry[:off?] && "text-[#6f6d68]") || "text-[#17161a]"
        ]}>
          {@step.entry.name}
        </span>
        <span
          :if={@step.entry[:note]}
          class="block truncate text-[11px] font-medium text-[#6f6d68] max-[980px]:whitespace-normal"
        >
          {@step.entry.note}
        </span>
        <span
          :if={@step.entry[:stock]}
          class={[
            "hidden truncate text-[11px] font-semibold max-[760px]:block",
            stock_color(@step.entry)
          ]}
        >
          {Bidi.dotted([@step.entry[:price], @step.entry.stock])}
        </span>
      </span>
      <span
        :if={@step.entry[:price]}
        class={[
          "w-[110px] flex-none text-[12.5px] font-semibold text-[#17161a] max-[760px]:hidden",
          Components.space_font()
        ]}
      >
        {@step.entry.price}
      </span>
      <span
        :if={@step.entry[:stock]}
        class={[
          "w-[82px] flex-none text-[11.5px] font-semibold max-[760px]:hidden",
          stock_color(@step.entry)
        ]}
      >
        {@step.entry.stock}
      </span>
      <span
        :if={@step.entry[:count]}
        class="flex-none text-end text-[11.5px] font-medium text-[#6f6d68]"
      >
        {@step.entry.count}
      </span>
      <Components.pill
        :if={@step.entry[:pill]}
        entry={@step.entry.pill}
        class="flex-none max-[640px]:hidden"
      />
      <span
        :if={@head || @step.entry[:share]}
        class="flex w-[110px] flex-none items-center gap-2 max-[640px]:hidden"
      >
        <Components.meter
          :if={@step.entry[:share]}
          value={@step.entry.share}
          max={100}
          label={@step.entry.name}
          shown={"#{@step.entry.share}%"}
          class="h-1.5 w-full"
        />
        <span class={["text-[11px] font-bold text-[#5c5a54]", Design.tone(:mute).fg]}>
          {@step.entry.share}%
        </span>
      </span>
      <span
        :if={@head && !@step.entry[:rate]}
        class="w-[70px] flex-none text-[11px] font-bold text-[#6f6d68] max-[640px]:hidden"
      >
        {gettext("none yet")}
      </span>
      <span
        :if={@step.entry[:rate]}
        class={[
          @head && "w-[70px]",
          "flex-none text-[11px] font-bold max-[640px]:hidden",
          Design.tone(@step.entry.rate.tone).fg
        ]}
        title={@step.entry.rate.label}
      >
        <span aria-hidden="true">{@step.entry.rate.text}</span>
        <span class="sr-only">{@step.entry.rate.label}</span>
      </span>
      <.moves step={@step} table={@table} />
      <Parts.row_buttons
        :if={@table.actions?}
        table={@table}
        record={@step.record}
        class={(@step.entry[:icons?] && @icons) || ""}
      />
    </div>
    """
  end

  defp stock_color(entry), do: Design.tone(entry[:stock_tone] || :mute).fg

  attr(:step, :map, required: true)
  attr(:table, :map, required: true)
  attr(:flow, :boolean, default: false)

  defp moves(assigns) do
    ~H"""
    <span :if={@step.moves?} class="relative z-[1] flex flex-none gap-1">
      <.move
        :for={{way, to, off?} <- ways(@step)}
        table={@table}
        id={@step.record.id}
        to={to}
        off={off?}
        way={way}
        flow={@flow}
        label={move_words(way, @step.entry.name, @flow)}
        testid={"#{@table.testid}-#{way}"}
      />
    </span>
    """
  end

  defp ways(%{place: place, last?: last?}),
    do: [{:up, place - 1, place == 0}, {:down, place + 1, last?}]

  attr(:table, :map, required: true)
  attr(:id, :any, required: true)
  attr(:to, :integer, required: true)
  attr(:off, :boolean, required: true)
  attr(:way, :atom, required: true)
  attr(:flow, :boolean, required: true)
  attr(:label, :string, required: true)
  attr(:testid, :string, required: true)

  defp move(assigns) do
    ~H"""
    <button
      type="button"
      phx-click={JS.push("custom_event", value: moved(@table, @id, @to), target: @table.myself)}
      disabled={@off}
      aria-label={@label}
      title={@label}
      class="mk-b2 inline-flex size-[26px] cursor-pointer items-center justify-center rounded-lg border border-[#ecebe6] bg-white text-[#5c5a54] disabled:cursor-default disabled:opacity-40 max-[640px]:size-11"
      data-testid={@testid}
    >
      <Components.glyph
        name={if @flow, do: "chevr", else: "chevd"}
        size={12}
        class={turned(@way, @flow)}
      />
    </button>
    """
  end

  defp moved(table, id, to),
    do: %{event: "move", values: Jason.encode!(%{list: table.static.id, id: id, to: to})}

  defp turned(:up, true),
    do: "rotate-180 rtl:rotate-0 max-[640px]:-rotate-90 max-[640px]:rtl:-rotate-90"

  defp turned(:down, true), do: "rtl:rotate-180 max-[640px]:rotate-90 max-[640px]:rtl:rotate-90"
  defp turned(:up, false), do: "rotate-180"
  defp turned(:down, false), do: nil

  defp move_words(:up, name, true), do: gettext("Move {$name} earlier", name: name)
  defp move_words(:down, name, true), do: gettext("Move {$name} later", name: name)
  defp move_words(:up, name, false), do: gettext("Move {$name} up", name: name)
  defp move_words(:down, name, false), do: gettext("Move {$name} down", name: name)

  @impl true
  def render_item(assigns) do
    assigns = assign(assigns, :table, Parts.prepare(assigns))

    ~H"""
    <Parts.row id={@id} table={@table} record={@record} />
    """
  end

  @impl true
  def render_loading(assigns), do: Parts.loading(assigns)
end
