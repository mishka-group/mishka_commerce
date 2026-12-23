# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Parts do
  @moduledoc """
  What the Commerce table templates share: the card around a list with its views, filters, picked
  rows' bar and foot, the four states a list has, and the grid of columns that turns into one card a
  row on a phone. Everything is read from the gervaz table's own `static` and `state`, so a template
  adds only its look.

  ## `template_options` every template takes

    * `testid`: the first part of the list's test ids; the id the page gives the table when not said
    * `min_width`: the pixels under which the columns scroll sideways, 860 when not said, and never less than
      the columns drawn need
    * `dense`: `true` for the 10px rows of Orders and Products, 13px otherwise
    * `more`: the words of the button that reads the next rows, a text or a function
    * `empty_text`: the line under the words of an empty list, a text or a function
    * `nothing`: `{module, function}` given the state of a list whose filters find nothing, for the `title`, the `text` and
      the words of the button (`clear`) that name what was looked for
    * `filter_labels`: `true` to show the names of the filters above them, for a list whose "Everyone" would not say
      of what; they are read out alone otherwise
    * `found`: a function of the number of rows that match, for the words beside the filters
    * `row_label`: the field a row's link and its tick are read out by, or `{module, function}` of the record,
      `:name` when not said
    * `above`: `{module, function}` of a component drawn over the card, given the table's `state`, such as the
      tiles that show the counts of its tabs
    * `foot`: `{module, function}` of the words under the list, given the counts of gervaz's `table_footer` and the
      table's state; "12 of 40 shown" while it gives none
    * `entry`: `{module, function}` that makes, from a record and the table's state, the map a card
      template draws; the record itself when not said. A field the reader may not read is `nil` in it
    * `columns_place`, `filters_place`, `bulk_place`: the places of `MishkaCommerce.Events` whose
      parts join the columns, the filters and the bar of picked rows, or `{module, function}` that gives one
      from the table's state
    * `picked_note`: `{module, function}` of the table's state that says, beside the number of picked rows, what can be done to them
    * `surface`: whether the list stands in a white card of its own, or `{module, function}` that says so from
      the table's state, for a list that is on a page of its own and in a card of another
    * `edit_template`: the name of the switchable template drawn as "Edit in a grid", off the switcher;
      `edit_button: false` when the page has a button of its own for it
    * `quiet`: the filters with no control of their own, set by a view or a button of the page. The form
      keeps their value, and a view that does not name them takes it off

  ## Who sees what

  Every column, filter, bulk action, row action and field goes through
  `MishkaCommerceWeb.Templates.Gate`, which asks gervaz's own rules, and the table names its hooks
  (`MishkaCommerceWeb.Templates.Gate.Hooks`), so an event sent by hand is refused too.

  A `layout` header, footer or notice of the resource is not drawn: the page has its own head
  (`MishkaCommerceWeb.Components.page_head/1`), and its notes stand there.

  ## A column on a phone

  Under 980px a row is a card. `ui do extra %{phone: …} end` says where a column goes in it: `:title` (the
  first line), `:aside` (its other end), `:line` (a line of its own), `:pill` (beside its like),
  `:hide`; without it the value takes half the width under its column's name.

  ## The column that stays

  In the edit grid one column stays in sight while the others scroll sideways: the first, or the one with
  `ui do extra %{stays: true} end`, for a list whose first column does not tell its rows apart.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaGervaz.Helpers, only: [dynamic_component: 1, resolve_label: 1]

  alias MishkaCmsCoreWeb.Live.Admin.PageParts
  alias MishkaCommerceWeb.{Components, Slots}
  alias MishkaCommerceWeb.Shared.FormWindow
  alias MishkaCommerceWeb.Templates.Gate
  alias MishkaCommerceWeb.UIAdapter.{Icons, Pieces}
  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Table.Web.State
  alias Phoenix.LiveView.JS

  @link "absolute inset-0 z-0 cursor-pointer rounded-[inherit] border-0 bg-transparent p-0 outline-none focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-[#5b57d6]"
  @dark_button "inline-flex h-8 cursor-pointer items-center gap-1.5 rounded-[9px] border border-[#3a3940] bg-[#26252b] px-3 text-xs font-bold whitespace-nowrap text-white hover:bg-[#33323a] max-[640px]:h-11"

  @doc "The table's assigns with what every template reads: its options, state and shown columns."
  @spec prepare(map()) :: map()
  def prepare(%{static: static, state: state} = assigns) do
    options = Map.new(static.template_options || [])
    features = static.features || []
    bulk = Gate.bulk_actions(static, state)
    parts = parts(options, state)

    assigns
    |> assign(Map.new([:before_table, :filter_actions, :table_footer], &{&1, assigns[&1] || []}))
    |> assign(
      options: options,
      testid: options[:testid] || to_string(static.id),
      columns: Gate.columns(static, state),
      bulk: bulk,
      parts: parts,
      row_drawer: drawer(assigns[:row_drawer], state),
      ticks?: :select in features and (bulk != [] or parts.bulk_place != []),
      actions?: Gate.buttons?(static, state)
    )
    |> assign(reading(state, assigns[:failed?] == true))
  end

  defp reading(%{loading: loading, has_initial_data?: read?} = state, failed?) do
    %{
      loading?: loading in [:initial, :loading] and state.loading_type != :more,
      failed_first?: failed? and not read?,
      failed_more?: loading == :error and read?
    }
  end

  # A drawer opened by an event the reader has no button for stays closed.
  defp drawer(%{action: action, record: record} = drawer, state) do
    if Gate.allowed?(action, record, state), do: %{drawer | record: Gate.open(record)}
  end

  defp drawer(_none, _state), do: nil

  defp parts(options, %{current_user: user} = state) when is_map(user) do
    Map.new([:columns_place, :filters_place, :bulk_place], fn place ->
      {place, if(name = place(options[place], state), do: Slots.parts(name, user), else: [])}
    end)
  end

  defp parts(_options, _state), do: %{columns_place: [], filters_place: [], bulk_place: []}

  defp place({module, function}, state), do: apply(module, function, [state])
  defp place(name, _state), do: name

  @doc "What a card template draws for `record`: the map of the `entry` option, or the record."
  @spec entry(map(), map(), map()) :: map()
  def entry(%{entry: {module, function}}, record, state),
    do: apply(module, function, [Gate.seen(record, state), state])

  def entry(_options, record, state), do: Gate.seen(record, state)

  @doc "The words a record is read out by."
  @spec row_label(map(), map()) :: String.t()
  def row_label(options, record) do
    case read_label(options[:row_label] || :name, record) do
      label when is_binary(label) and label != "" -> label
      _none -> gettext("Open")
    end
  end

  defp read_label({module, function}, record), do: apply(module, function, [record])
  defp read_label(field, record), do: Map.get(record, field)

  ## The card around a list

  @doc "Whether the list stands in a white card of its own: the option `surface`, or `{module, function}` of the state."
  @spec surface?(map(), boolean()) :: boolean()
  def surface?(%{options: %{surface: {module, function}}, state: state}, _default),
    do: apply(module, function, [state])

  def surface?(%{options: options}, default), do: Map.get(options, :surface, default)

  @doc """
  The whole list: the page's own rows above it, the filters, the bar of the picked rows, one of the four
  states or the rows of the inner block, and the foot. Takes the assigns `prepare/1` made, and stands in
  the template's own root element, `<div id={@static.id}>`, which a LiveComponent has to begin with. `surface`
  off draws it without the white card, for cards that stand on the page itself.
  """
  attr(:table, :map, required: true, doc: "the assigns `prepare/1` made")
  attr(:surface, :boolean, default: true)
  attr(:filters, :boolean, default: true)

  attr(:keep, :boolean,
    default: false,
    doc: "the inner block stays when no row is shown, and hides its rows itself (`shown/1`)"
  )

  attr(:class, :any, default: nil)
  slot(:inner_block, required: true)
  slot(:lead, doc: "between the page's own rows and the filters")

  @spec list(map()) :: Phoenix.LiveView.Rendered.t()
  def list(assigns) do
    %{state: state} = table = assigns.table
    given = %{state: state, static: table.static, myself: table.myself}

    assigns =
      assign(assigns,
        given: given,
        shown: shown(table),
        nothing: nothing(table),
        first: first(table),
        filtered?: map_size(State.reader_filter_values(state)) > 0
      )

    ~H"""
    {above(@table)}
    <div
      class={[
        "min-w-0",
        @surface && "overflow-hidden max-[980px]:overflow-visible",
        @surface && Components.surface(),
        @surface &&
          "max-[980px]:rounded-none max-[980px]:border-0 max-[980px]:bg-transparent max-[980px]:shadow-none",
        @class
      ]}
      aria-busy={@table.loading? && "true"}
      data-testid={@table.testid}
    >
      {render_slot(@table.before_table, @given)}
      {render_slot(@lead)}
      <.filters :if={@filters} table={@table} given={@given} />
      <div :if={@table.ticks?} id={"#{@table.static.id}-picked"}><.picked_bar table={@table} /></div>
      <div :if={@keep} id={"#{@table.static.id}-body"}>{render_slot(@inner_block)}</div>
      <Components.list_state
        :if={@shown == :loading}
        state={:loading}
        rows={Shared.skeleton_rows(@table.static, @table.state)}
        testid={@table.testid}
      />
      <Components.list_state
        :if={@shown == :error}
        state={:error}
        target={@table.myself}
        testid={@table.testid}
      />
      <Components.list_state
        :if={@shown == :empty and @filtered?}
        state={:nothing_found}
        title={@nothing[:title] || words(empty(@table)[:filtered_message])}
        text={@nothing[:text]}
        clear_label={@nothing[:clear]}
        target={@table.myself}
        testid={@table.testid}
      />
      <button
        :if={@shown == :empty and not @filtered? and @first}
        type="button"
        phx-click={FormWindow.open(@first.window)}
        aria-haspopup="dialog"
        class="w-full cursor-pointer rounded-xl border border-dashed border-[#dcdad3] bg-[#faf9f6] px-3.5 py-3 text-start text-[12px] font-semibold text-[#6f6d68] hover:border-[#cfcdf5] max-[640px]:min-h-11"
        data-testid={@table.testid <> "-first"}
      >
        {@first.text}
      </button>
      <Components.list_state
        :if={@shown == :empty and not @filtered? and !@first}
        state={:empty}
        title={words(empty(@table)[:message])}
        icon={icon(empty(@table)[:icon])}
        text={words(@table.options[:empty_text])}
        testid={@table.testid}
      >
        <Components.action_button
          :if={get_in(empty(@table), [:action, :path])}
          variant={:primary}
          icon="plus"
          navigate={get_in(empty(@table), [:action, :path])}
          data-testid={@table.testid <> "-empty-action"}
        >
          {words(get_in(empty(@table), [:action, :label]))}
        </Components.action_button>
      </Components.list_state>
      <div :if={!@keep} id={"#{@table.static.id}-body"} class={[@shown != :rows && "hidden"]}>
        {render_slot(@inner_block)}
      </div>
      <.foot :if={@shown == :rows} table={@table} surface={@surface} />
      {Shared.render_overlays(@table)}
    </div>
    """
  end

  defp nothing(%{options: %{nothing: {module, function}}, state: state}),
    do: apply(module, function, [state])

  defp nothing(_table), do: %{}

  defp first(%{options: %{first: {module, function}}}), do: apply(module, function, [])
  defp first(_table), do: nil

  defp above(%{options: %{above: {module, function}}, state: state}),
    do: apply(module, function, [%{__changed__: nil, state: state}])

  defp above(_table), do: nil

  @doc "What stands where the rows are: the rows, or why there are none."
  @spec shown(map()) :: :loading | :error | :empty | :rows
  def shown(%{loading?: true}), do: :loading
  def shown(%{failed_first?: true}), do: :error
  def shown(%{empty?: true}), do: :empty
  def shown(_table), do: :rows

  defp empty(%{static: %{config: config}}), do: Map.get(config, :empty_state) || %{}

  defp icon(name) when is_binary(name), do: Icons.path(name) && name
  defp icon(_none), do: nil

  @doc "The words of an option: a text, or a function that gives one."
  @spec words(term()) :: String.t() | nil
  def words(words), do: resolve_label(words)

  ## Filters

  attr(:table, :map, required: true)
  attr(:given, :map, required: true)

  defp filters(assigns) do
    %{static: static, state: state, options: options} = assigns.table

    all = Shared.merge_relation_filter_state(static.filters, state.relation_filter_state || %{})
    shown? = :filter in (static.features || [])
    filters = if shown?, do: Gate.filters(all, static, state), else: []
    {quiet, filters} = Enum.split_with(filters, &(&1.name in (options[:quiet] || [])))
    {tabs, others} = Enum.split_with(filters, &(&1.type == :tabs))

    assigns =
      assign(assigns,
        all: all,
        tabs: Enum.reject(tabs, &(&1.name == options[:lanes])),
        others: others,
        found: found(options[:found], state),
        quiet: quiet,
        switch: switch(static, options),
        edit: edit_template(assigns.table) || nil
      )

    ~H"""
    <div
      :if={
        @tabs != [] or @others != [] or @table.state.supports_archive or @table.filter_actions != [] or
          @switch != [] or @edit != nil or
          @table.parts.filters_place != []
      }
      id={"#{@table.static.id}-filters"}
      class={[
        "mk-filters flex flex-wrap items-end gap-2 px-5 pt-2.5 pb-3 max-[980px]:px-0",
        @table.options[:filter_labels] && "mk-labelled",
        match?([%{type: :text}], @others) && "min-[641px]:[&>form>div:last-child]:max-w-[280px]"
      ]}
      data-testid={@table.testid <> "-filters"}
    >
      <form
        :if={@tabs != [] or @others != []}
        id={"#{@table.static.stream_name}-filter"}
        phx-change="filter"
        phx-submit="filter"
        phx-target={@table.myself}
        class="contents"
      >
        <Pieces.hidden_input
          :for={filter <- @quiet}
          name={filter.name}
          value={@table.state.filter_values[filter.name]}
        />
        <div
          :for={filter <- @tabs}
          class="mk-tabs -mx-5 mb-1 basis-[calc(100%+40px)] px-5 max-[980px]:mx-0 max-[980px]:basis-full max-[980px]:px-0"
        >
          <Shared.render_filter
            filter={filter}
            all_filters={@all}
            state={@table.state}
            static={@table.static}
            myself={@table.myself}
          />
        </div>
        <Shared.render_filter
          :for={filter <- @others}
          filter={filter}
          all_filters={@all}
          state={@table.state}
          static={@table.static}
          myself={@table.myself}
        />
      </form>
      <PageParts.part
        :for={part <- @table.parts.filters_place}
        part={part}
        id={"#{@table.static.id}-filter-#{part.key}"}
        record={nil}
        context={Map.put(Slots.context(@table.state.current_user), :table, @table.myself)}
      />
      <span
        :if={@found}
        role="status"
        class="ms-auto self-end pb-2.5 text-xs font-semibold text-[#6f6d68]"
        data-testid={@table.testid <> "-found"}
      >
        {@found}
      </span>
      <div class={[
        "flex flex-wrap items-center gap-2 max-[640px]:ms-0",
        !@found && "ms-auto"
      ]}>
        <.dynamic_component
          :if={@table.state.supports_archive}
          module={@table.static.ui_adapter}
          function={:archive_toggle}
          table_id={@table.static.id}
          archive_status={@table.state.archive_status}
          myself={@table.myself}
        />
        {render_slot(@table.filter_actions, @given)}
        <Components.action_button
          :if={@edit}
          variant={:small}
          icon="grid"
          phx-click="switch_template"
          phx-value-template={@edit.name()}
          phx-target={@table.myself}
          data-testid={@table.testid <> "-edit-grid"}
        >
          {@edit.label()}
        </Components.action_button>
        <div
          :if={@switch != []}
          role="group"
          aria-label={gettext("How the list looks")}
          class="flex gap-[3px] rounded-[10px] border border-[#ecebe6] bg-[#f6f5f2] p-[3px]"
          data-testid={@table.testid <> "-switch"}
        >
          <button
            :for={template <- @switch}
            type="button"
            phx-click="switch_template"
            phx-value-template={template.name()}
            phx-target={@table.myself}
            aria-pressed={to_string(template == @table.state.template)}
            class={[
              "flex h-7 cursor-pointer items-center rounded-[7px] border-0 px-3 text-[11.5px] font-bold max-[640px]:h-10",
              (template == @table.state.template &&
                 "bg-white text-[#17161a] shadow-[0_1px_2px_rgba(30,28,24,0.08)]") ||
                "bg-transparent text-[#5c5a54]"
            ]}
          >
            {template.label()}
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp found(words, %{total_count: count}) when is_function(words, 1) and is_integer(count),
    do: words.(count)

  defp found(_words, _state), do: nil

  defp switch(static, options) do
    looks = if Shared.show_switcher?(static), do: static.switchable_templates, else: []

    case Enum.reject(looks, &(&1.name() == options[:edit_template])) do
      [_first, _second | _more] = templates -> templates
      _one -> []
    end
  end

  defp edit_template(%{options: options, static: static, state: state}) do
    options[:edit_template] && options[:edit_button] != false &&
      options[:edit_template] != state.template.name() &&
      Gate.opens?(static, state, :edit_cells) &&
      Enum.find(static.switchable_templates || [], &(&1.name() == options[:edit_template]))
  end

  ## Picked rows

  attr(:table, :map, required: true)

  defp picked_bar(assigns) do
    count = Shared.bulk_selection_count(assigns.table.state)

    assigns =
      assign(assigns,
        picked?: is_nil(count) or count > 0,
        count: count,
        note: if(count != 0, do: picked_note(assigns.table)),
        bulk: Enum.map(assigns.table.bulk, &dark/1)
      )

    ~H"""
    <div
      :if={@table.ticks? and @picked?}
      role="region"
      aria-label={gettext("The picked rows")}
      class={[
        "mk-in mx-5 mb-3 flex flex-wrap items-center gap-2 rounded-xl py-2 ps-4 pe-2.5 text-white max-[980px]:mx-0",
        Components.dark_block()
      ]}
      data-testid={@table.testid <> "-picked"}
    >
      <span class="text-[13px] font-bold" role="status">{picked_words(@count)}</span>
      <span
        :if={@note}
        class="text-[12px] font-semibold text-[#b9b7c0]"
        data-testid={@table.testid <> "-picked-note"}
      >
        {@note}
      </span>
      <span class="flex-1"></span>
      <.dynamic_component
        :for={action <- @bulk}
        module={@table.static.ui_adapter}
        function={:bulk_action_button}
        action={action}
        count={@count}
        myself={@table.myself}
      />
      <button
        :for={part <- @table.parts.bulk_place}
        type="button"
        phx-click={JS.push("commerce_bulk_part", value: picked(@table.state, part))}
        class={[dark_button(), "border-[#56529f]! bg-[#34326b]!"]}
        data-testid={@table.testid <> "-bulk-part"}
      >
        <Components.glyph name="plug" size={12} />{Slots.label(part)}
      </button>
      <button
        type="button"
        phx-click={
          JS.push("clear_selection", target: @table.myself) |> Shared.uncheck_all(@table.static.id)
        }
        aria-label={gettext("Pick no row")}
        title={gettext("Pick no row")}
        class="inline-flex size-8 cursor-pointer items-center justify-center rounded-[9px] border-0 bg-transparent text-[#b9b7c0] hover:text-white max-[640px]:size-11"
        data-testid={@table.testid <> "-clear-picked"}
      >
        <Components.glyph name="x" size={14} />
      </button>
    </div>
    """
  end

  defp picked_note(%{options: %{picked_note: {module, function}}, state: state}),
    do: apply(module, function, [state])

  defp picked_note(_says_nothing), do: nil

  defp dark_button, do: @dark_button

  defp dark(%{ui: ui} = action) when is_map(ui),
    do: %{action | ui: %{ui | class: Map.get(ui, :class) || dark_class(ui)}}

  defp dark(action), do: action

  defp dark_class(%{extra: %{tone: :danger}}),
    do: @dark_button <> " border-[#5a3440]! bg-[#3a2229]! text-[#ffd9e1]!"

  defp dark_class(_ui), do: @dark_button

  defp picked_words(nil), do: gettext("Every row is picked")

  defp picked_words(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} row picked}}\n* {{{$count} rows picked}}",
        count: count
      )

  defp picked(%{select_all?: true} = state, part),
    do: %{key: part.key, all: true, ids: MapSet.to_list(state.excluded_ids)}

  defp picked(state, part),
    do: %{key: part.key, all: false, ids: MapSet.to_list(state.selected_ids)}

  ## The foot

  # A list with no ground of its own has a foot only while more waits.
  attr(:table, :map, required: true)
  attr(:surface, :boolean, required: true)

  defp foot(assigns) do
    %{static: static, state: state} = assigns.table
    kind = Shared.pagination_type(static)

    assigns =
      assign(assigns,
        paged?: :paginate in (static.features || []) or assigns.table[:foot?] == true,
        kind: kind,
        more?: kind in [:load_more, :infinite] and state.has_more?,
        counts: Shared.table_counts(state)
      )

    ~H"""
    <div
      :if={@table.failed_more?}
      class="flex items-center justify-center gap-3 border-t border-[#f0efea] bg-[#fdeef1] px-5 py-2.5 text-xs font-semibold text-[#a53a52]"
      role="alert"
      data-testid={@table.testid <> "-more-failed"}
    >
      {gettext("The next rows could not be read.")}
      <Components.action_button
        variant={:small}
        icon="refresh"
        phx-click="load_more"
        phx-target={@table.myself}
      >
        {gettext("Try again")}
      </Components.action_button>
    </div>
    <div
      :if={@paged? and @kind in [:load_more, :infinite] and (@surface or @more?)}
      class="flex flex-wrap items-center justify-between gap-2 px-5 py-3 text-xs font-medium text-[#6f6d68] max-[980px]:px-0"
      data-testid={@table.testid <> "-foot"}
    >
      <span role="status">{foot_words(@table, @counts) || shown_words(@counts)}</span>
      <Shared.render_load_more
        :if={@more?}
        static={@table.static}
        state={@table.state}
        myself={@table.myself}
        label={words(@table.options[:more])}
        class={Components.button_class(:small)}
      />
    </div>
    <div :if={@paged? and @kind not in [:load_more, :infinite]} class="px-5 py-3 max-[980px]:px-0">
      {Shared.render_pagination(@table)}
    </div>
    {render_slot(@table.table_footer, @counts)}
    """
  end

  defp foot_words(%{options: %{foot: {module, function}}, state: state}, counts),
    do: apply(module, function, [counts, state])

  defp foot_words(_table, _counts), do: nil

  # A read that cannot count says as many as it has read, while more wait.
  defp shown_words(%{shown: shown, total: total, more?: more?})
       when is_integer(total) and (total > shown or not more?),
       do: gettext("{$shown} of {$total} shown", shown: shown, total: total)

  defp shown_words(%{shown: shown}), do: gettext("{$shown} shown", shown: shown)

  ## The grid of columns

  # The room of `px-5` and `gap-3`, the classes of every row.
  @side 20
  @gap 12

  @doc "The `grid-template-columns` of a row: the tick, the columns, a plugin's columns, the buttons."
  @spec tracks(map()) :: String.t()
  def tracks(table), do: "grid-template-columns: " <> Enum.join(all_tracks(table), " ")

  defp all_tracks(%{
         columns: columns,
         parts: parts,
         ticks?: ticks?,
         actions?: actions?,
         static: static
       }) do
    own = Enum.map(columns, &track/1)
    joined = Enum.map(parts.columns_place, fn _part -> "minmax(90px,1fr)" end)
    buttons = if actions?, do: [actions_track(static)], else: []
    tick = if ticks?, do: ["18px"], else: []

    tick ++ own ++ joined ++ buttons
  end

  defp least_width(table) do
    tracks = all_tracks(table)
    room = 2 * @side + (length(tracks) - 1) * @gap
    Enum.max([table.options[:min_width] || 860, Enum.sum_by(tracks, &least/1) + room])
  end

  defp least(track) do
    case Regex.run(~r/(\d+)px/, track) do
      [_all, pixels] -> String.to_integer(pixels)
      nil -> 0
    end
  end

  defp track(%{ui: %{width: width}}) when is_binary(width), do: width
  defp track(_column), do: "minmax(0,1fr)"

  defp actions_track(%{row_actions_layout: %{width: width}}) when is_binary(width), do: width
  defp actions_track(_static), do: "130px"

  @doc "The frame that scrolls the columns sideways, and gives them up under 980px."
  attr(:table, :map, required: true)
  attr(:class, :any, default: nil)
  slot(:inner_block, required: true)

  @spec sheet(map()) :: Phoenix.LiveView.Rendered.t()
  def sheet(assigns) do
    ~H"""
    <div class={["overflow-x-auto max-[980px]:overflow-visible", @class]}>
      <div
        role="table"
        aria-label={words(@table.options[:label]) || gettext("The list")}
        class="relative min-w-(--commerce-sheet) max-[980px]:min-w-0"
        style={"--commerce-sheet: #{least_width(@table)}px"}
      >
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  @doc """
  What keeps `column` in sight while its sheet is scrolled sideways on a wide page, `nil` for a column that
  scrolls away: the one of `columns` with `extra %{stays: true}` stays, the first when none has it.
  """
  @spec stays([map()], map()) :: String.t() | nil
  def stays([first | _rest] = columns, column) do
    staying = Enum.find(columns, first, &(ui(&1, :extra)[:stays] == true))

    if staying.name == column.name,
      do:
        "min-[981px]:sticky min-[981px]:start-0 min-[981px]:z-[1] min-[981px]:-ms-3 min-[981px]:ps-3"
  end

  @doc "The names of the columns, the sortable ones as buttons, with the tick that picks every row."
  attr(:table, :map, required: true)
  attr(:stays, :boolean, default: false, doc: "one column stays in sight (`stays/2`)")

  @spec head(map()) :: Phoenix.LiveView.Rendered.t()
  def head(assigns) do
    ~H"""
    <div
      role="row"
      class="grid items-center gap-3 border-y border-[#f0efea] bg-[#faf9f6] px-5 py-2.5 text-xs font-semibold text-[#5c5a54] max-[980px]:hidden"
      style={tracks(@table)}
    >
      <span :if={@table.ticks?} role="columnheader">
        <.tick
          table={@table}
          name="select_all"
          value="all"
          checked={@table.state.select_all?}
          label={gettext("Pick every row")}
          class="gervaz-select-all-checkbox mk-check"
          click={all_js(@table)}
        />
      </span>
      <span
        :for={column <- @table.columns}
        role="columnheader"
        aria-sort={sorted(@table, column)}
        class={[
          "min-w-0",
          align(column),
          ui(column, :header_class),
          @stays && [stays(@table.columns, column), "min-[981px]:bg-[#faf9f6]"]
        ]}
      >
        <button
          :if={sortable?(@table, column)}
          type="button"
          phx-click="sort"
          phx-value-column={column.name}
          phx-target={@table.myself}
          class="inline-flex max-w-full cursor-pointer items-center gap-1 border-0 bg-transparent p-0 text-inherit [font:inherit] hover:text-[#17161a]"
          data-testid={@table.testid <> "-sort"}
        >
          <span class="truncate">{column_label(column)}</span>
          <span
            aria-hidden="true"
            class={(sorted(@table, column) && "text-[#5b57d6]") || "text-[#a6a49d]"}
          >
            {arrow(sorted(@table, column))}
          </span>
        </button>
        <span :if={!sortable?(@table, column)} class="block truncate">{column_label(column)}</span>
      </span>
      <span :for={part <- @table.parts.columns_place} role="columnheader" class="truncate">
        {Slots.label(part)}
      </span>
      <span :if={@table.actions?} role="columnheader">
        <span class="sr-only">{gettext("Actions")}</span>
      </span>
    </div>
    """
  end

  defp all_js(%{state: %{select_all?: true}, static: static, myself: myself}),
    do: "toggle_select_all" |> JS.push(target: myself) |> Shared.uncheck_all(static.id)

  defp all_js(%{static: static, myself: myself}),
    do: "toggle_select_all" |> JS.push(target: myself) |> Shared.check_all_table(static.id)

  @doc "The words of a column's head."
  @spec column_label(map()) :: String.t()
  def column_label(%{label: label, name: name} = column) do
    resolve_label(label) || resolve_label(ui(column, :label)) ||
      Phoenix.Naming.humanize(name)
  end

  defp sortable?(%{static: static}, column),
    do: :sort in (static.features || []) and column.name in (static.sortable_columns || [])

  defp sorted(%{static: static, state: state}, column) do
    field = static.sort_field_map |> Kernel.||(%{}) |> Map.get(column.name) |> first(column.name)

    case List.first(state.sort_fields || []) do
      {^field, :asc} -> "ascending"
      {^field, :desc} -> "descending"
      _other -> nil
    end
  end

  defp first([field | _more], _name), do: field
  defp first(_none, name), do: name

  defp arrow("ascending"), do: "↑"
  defp arrow("descending"), do: "↓"
  defp arrow(_none), do: "↕"

  @doc "The side a column's cells stand on."
  @spec align(map()) :: String.t()
  def align(column)
  def align(%{ui: %{align: :right}}), do: "text-end"
  def align(%{ui: %{align: :center}}), do: "text-center"
  def align(_column), do: "text-start"

  @doc "One record in the columns; under 980px, one card."
  attr(:id, :string, required: true)
  attr(:table, :map, required: true)
  attr(:record, :any, required: true)
  attr(:class, :any, default: nil)
  attr(:rest, :global)

  @spec row(map()) :: Phoenix.LiveView.Rendered.t()
  def row(assigns) do
    assigns = assign(assigns, :record, Gate.open(assigns.record))

    ~H"""
    <div
      id={@id}
      role="row"
      class={[
        "mk-row gervaz-row relative grid items-center gap-3 text-[12.5px] font-semibold text-[#17161a] border-b border-[#f0efea] px-5 has-[.gervaz-row-checkbox:checked]:bg-[#f8f7fe]",
        (@table.options[:dense] && "py-2.5") || "py-[13px]",
        "max-[980px]:mb-2.5 max-[980px]:flex max-[980px]:flex-wrap max-[980px]:gap-x-3 max-[980px]:gap-y-2 max-[980px]:rounded-2xl max-[980px]:border max-[980px]:border-[#ecebe6] max-[980px]:bg-white max-[980px]:p-3.5",
        Shared.arrived?(@record) && "mk-new",
        @class
      ]}
      style={tracks(@table)}
      data-testid={@table.testid <> "-row"}
      {@rest}
    >
      <.open_link table={@table} record={@record} />
      <span
        :if={@table.ticks?}
        id={"#{@id}-tick"}
        role="cell"
        class="relative z-[1] max-[980px]:order-0"
      >
        <.record_tick table={@table} record={@record} />
      </span>
      <div
        :for={column <- @table.columns}
        role="cell"
        class={["min-w-0", align(column), phone(column), ui(column, :class)]}
      >
        <span
          :if={is_nil(place(column))}
          class="hidden text-[10.5px] font-bold text-[#6f6d68] max-[980px]:block"
          aria-hidden="true"
        >
          {column_label(column)}
        </span>
        <Shared.render_cell
          column={column}
          record={@record}
          static={@table.static}
          state={@table.state}
        />
      </div>
      <div
        :for={part <- @table.parts.columns_place}
        role="cell"
        class="relative z-[1] min-w-0 max-[980px]:order-4 max-[980px]:basis-[calc(50%-6px)]"
        data-testid={@table.testid <> "-part"}
      >
        <span
          class="hidden text-[10.5px] font-bold text-[#6f6d68] max-[980px]:block"
          aria-hidden="true"
        >
          {Slots.label(part)}
        </span>
        <PageParts.part
          part={part}
          id={"#{@id}-#{part.key}"}
          record={@record}
          context={Slots.context(@table.state.current_user)}
        />
      </div>
      <.row_buttons :if={@table.actions?} table={@table} record={@record} />
    </div>
    """
  end

  @in_row "justify-end max-[980px]:order-5 max-[980px]:empty:hidden [&_button]:whitespace-nowrap max-[640px]:[&_button:not([role=switch])]:min-h-11 max-[640px]:[&_a]:min-h-11"
  @buttons "max-[980px]:basis-full max-[980px]:justify-stretch"
  @menu "max-[980px]:ms-auto max-[640px]:[&_button]:min-w-11"

  @doc "The buttons of a record, over the link that opens it."
  attr(:table, :map, required: true)
  attr(:record, :any, required: true)

  attr(:class, :any,
    default: nil,
    doc:
      "in place of the look in a row: a line of its own under 980px, or the end of the last line for a menu alone"
  )

  @spec row_buttons(map()) :: Phoenix.LiveView.Rendered.t()
  def row_buttons(assigns) do
    place = if menu_only?(assigns.table.static), do: @menu, else: @buttons
    assigns = assign(assigns, :look, [@in_row, place])

    ~H"""
    <div
      id={"#{@table.static.id}-#{@record.id}-buttons"}
      role="cell"
      class={[
        "relative z-[1] flex min-w-0 items-center gap-1.5 [&_.lbl]:whitespace-nowrap [&>div]:flex-wrap min-[981px]:[&>div]:justify-end",
        @class || @look
      ]}
    >
      <Shared.render_row_actions
        row_actions={Gate.buttons(@table.static)}
        record={@record}
        static={@table.static}
        state={@table.state}
        myself={@table.myself}
      />
    </div>
    """
  end

  defp menu_only?(%{row_actions_layout: %{inline: [_first | _more]}}), do: false
  defp menu_only?(%{row_actions_layout: %{dropdown: [_menu]}}), do: true
  defp menu_only?(_buttons), do: false

  @doc "The whole row or card as one link, when the resource's `row` block opens something."
  attr(:table, :map, required: true)
  attr(:record, :any, required: true)

  @spec open_link(map()) :: Phoenix.LiveView.Rendered.t()
  def open_link(assigns) do
    %{static: static, state: state, options: options} = assigns.table

    assigns =
      assign(assigns,
        id: "#{static.id}-#{assigns.record.id}-open",
        path: Shared.row_path(static, assigns.record, state),
        event: Shared.row_event(static, assigns.record),
        label: row_label(options, assigns.record),
        link: @link
      )

    ~H"""
    <.link :if={@path} id={@id} navigate={@path} class={@link} data-testid={@table.testid <> "-open"}>
      <span class="sr-only">{@label}</span>
    </.link>
    <button
      :if={@event}
      id={@id}
      type="button"
      phx-click={JS.push(elem(@event, 0), value: elem(@event, 1))}
      class={@link}
      data-testid={@table.testid <> "-open"}
    >
      <span class="sr-only">{@label}</span>
    </button>
    """
  end

  @doc """
  The tick that picks a record. The row is drawn again as it is picked, and the bar of picked rows comes in above.
  The browser keeps the tick in its place, and the keyboard on it, only when everything around and before it is known
  by an `id` and nothing new comes between: so each of those has one, and the bar comes in a place that is always
  there.
  """
  attr(:table, :map, required: true)
  attr(:record, :any, required: true)

  @spec record_tick(map()) :: Phoenix.LiveView.Rendered.t()
  def record_tick(assigns) do
    ~H"""
    <.tick
      table={@table}
      name="select_row"
      value={@record.id}
      checked={Shared.record_checked?(@table.state, @record.id)}
      label={gettext("Pick {$row}", row: row_label(@table.options, @record))}
      class="gervaz-row-checkbox mk-check"
      click="toggle_select"
    />
    """
  end

  attr(:table, :map, required: true)
  attr(:name, :string, required: true)
  attr(:value, :any, required: true)
  attr(:checked, :boolean, required: true)
  attr(:label, :string, required: true)
  attr(:class, :string, required: true)
  attr(:click, :any, required: true)

  defp tick(assigns) do
    ~H"""
    <.dynamic_component
      module={@table.static.ui_adapter}
      function={:checkbox}
      look={:tick}
      id={"#{@table.static.id}-#{@name}-#{@value}"}
      name={@name}
      value={@value}
      checked={@checked}
      label={@label}
      class={@class}
      phx-click={@click}
      phx-target={@table.myself}
      phx-value-id={@value}
    />
    """
  end

  # The `ui` of a column without one is an empty list.
  defp ui(%{ui: %{} = ui}, key), do: Map.get(ui, key)
  defp ui(_column, _key), do: nil

  defp place(%{ui: %{extra: %{phone: place}}}), do: place
  defp place(_column), do: nil

  defp phone(column), do: column |> place() |> phone_class()

  defp phone_class(:title), do: "max-[980px]:order-1 max-[980px]:grow max-[980px]:basis-[60%]"
  defp phone_class(:aside), do: "max-[980px]:order-2 max-[980px]:ms-auto max-[980px]:text-end"
  defp phone_class(:line), do: "max-[980px]:order-3 max-[980px]:basis-full max-[980px]:text-start"
  defp phone_class(:pill), do: "max-[980px]:order-3 max-[980px]:text-start"
  defp phone_class(:hide), do: "max-[980px]:hidden"

  defp phone_class(nil),
    do: "max-[980px]:order-4 max-[980px]:basis-[calc(50%-6px)] max-[980px]:text-start"

  ## Before the first answer

  @doc "The list before the table has a state: its grey rows."
  @spec loading(map()) :: Phoenix.LiveView.Rendered.t()
  def loading(assigns) do
    assigns = assign(assigns, :testid, testid(assigns[:static]))

    ~H"""
    <div class={Components.surface()} aria-busy="true">
      <Components.list_state state={:loading} testid={@testid} />
    </div>
    """
  end

  defp testid(%{template_options: options, id: id}),
    do: (options || [])[:testid] || to_string(id)

  defp testid(_static), do: "commerce-list"
end
