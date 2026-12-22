# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.EditGrid.Sheet do
  @moduledoc """
  The cells of `MishkaCommerceWeb.Templates.EditGrid` and what was typed into them, until it is saved.

    * **What is typed is kept** until it is saved or left on purpose. A filter, a search or another page takes a row out of
      sight and not its changes: the bar counts them, and Save saves them too. A cell typed back to its first value is no change
      any more.
    * **A box never changes under the person.** The browser leaves the box somebody stands in as it is, also after they left
      it, and tells nobody. So the number in a box stays, the cell says what the record is now, and a press on "Show it" draws
      a new box with that. What each box shows, and the value of the record it stands for, are in `boxes`.
    * **A save compares with what the box showed.** When the record says something else than the box stood for, somebody
      changed it meanwhile: nothing is saved, the cell says what it is now, and a second save keeps what was typed.
    * **Enter saves what stands in the box**, though the browser has not told of it yet. So Save is never `disabled`, which
      would stop Enter too: with nothing typed it is drawn pale and does nothing.
    * **A wrong cell says so when it is left**, through the option `check`, and stops the save: all of it is saved, or nothing
      and the bar names the first cell that needs a look. What only the resource can refuse comes back from `save`, with the
      rest kept.
    * **A saved box says what was typed**, "13" for 13.00, and stands for what was saved.

  After a save the page is told `{:commerce_grid, :saved, ids}`, with the ids of the records that were kept. Leaving with
  changes is asked first: Cancel here, a link of the admin through
  `MishkaCommerceWeb.Templates.EditGrid.Leaving.attach/1`, a closed tab by the browser.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaGervaz.Helpers, only: [dynamic_component: 1]
  import MishkaGervaz.Table.Behaviours.Template, only: [get_cell_value: 2]

  alias MishkaCmsCoreWeb.Live.Admin.PageParts
  alias MishkaCommerceWeb.{Components, Slots}
  alias MishkaCommerceWeb.Templates.EditGrid.Leaving
  alias MishkaCommerceWeb.Templates.{Gate, Parts}
  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Table.Web.Live
  alias Phoenix.LiveView.JS

  @input "h-8 w-full rounded-lg border px-2 text-xs font-semibold text-[#17161a] outline-none focus:border-[#5b57d6] max-[640px]:h-11"

  @clean %{
    drafts: %{},
    wrong: %{},
    errors: %{},
    pressed?: false,
    saved?: false,
    leaving?: false
  }

  @impl true
  def mount(socket),
    do: {:ok, socket |> assign(@clean) |> assign(rows: [], names: %{}, boxes: %{})}

  @impl true
  def update(%{table: table, records: records} = assigns, socket) do
    rows = Enum.map(records, &row(table, &1))
    boxes = boxes(socket.assigns, rows)
    new_socket = socket |> assign(assigns) |> assign(rows: rows, boxes: boxes)
    {:ok, new_socket}
  end

  # The boxes on the screen stay as they are, and a new row brings new ones. A row out of sight keeps
  # those that were typed into, since its changes are still held against what they stood for.
  defp boxes(%{boxes: boxes, drafts: drafts, rows: before}, rows) do
    shown = MapSet.new(before, & &1.id)
    typed = Map.new(drafts, fn {id, fields} -> {id, Map.take(boxes[id], Map.keys(fields))} end)

    for %{id: id, cells: cells} <- rows, into: typed do
      old = if id in shown, do: boxes[id], else: typed[id]

      {id,
       for({name, %{} = cell} <- cells, into: %{}, do: {name, (old || %{})[name] || box(cell)})}
    end
  end

  defp box(%{value: value}, round \\ 0),
    do: %{shows: text(value), stands_for: text(value), round: round}

  defp row(table, record),
    do: %{record: Gate.open(record), id: to_string(record.id), cells: cells(table, record)}

  defp cells(%{columns: columns, static: static, state: state}, record) do
    case Gate.opens?(static, state, :edit_cells, record) do
      true -> Map.new(columns, &{to_string(&1.name), open_cell(&1, record, state)})
      false -> %{}
    end
  end

  # What a person may not read, they may not type over either.
  defp open_cell(column, record, state) do
    if not Gate.forbidden?(record, column.name), do: cell(column, Gate.open(record), state)
  end

  defp cell(%{ui: %{extra: %{edit: edit}}} = column, record, state) do
    case edit(edit, record, state) do
      nil -> nil
      cell -> Map.put_new_lazy(cell, :value, fn -> get_cell_value(record, column) end)
    end
  end

  defp cell(_column, _record, _state), do: nil

  defp edit({module, function}, record, state), do: apply(module, function, [record, state])
  defp edit(%{} = cell, _record, _state), do: cell

  @impl true
  def handle_event("change", params, socket),
    do: {:noreply, socket |> take(params) |> check() |> settle()}

  def handle_event("save", params, socket), do: {:noreply, socket |> take(params) |> save()}

  def handle_event("leave", _params, %{assigns: %{drafts: drafts}} = socket),
    do: {:noreply, assign(socket, :leaving?, drafts != %{})}

  def handle_event("stay", _params, socket), do: {:noreply, assign(socket, :leaving?, false)}
  def handle_event("cancel", _params, socket), do: {:noreply, assign(socket, @clean)}

  def handle_event("show", params, socket) do
    new_socket = socket |> show(params) |> check() |> settle()
    {:noreply, new_socket}
  end

  # A new box for each cell that is something else than its box stood for: the one pressed, or all nobody typed into.
  defp show(%{assigns: %{rows: rows, boxes: boxes, drafts: drafts}} = socket, params) do
    for %{id: id, cells: cells} <- rows,
        {name, %{} = cell} <- cells,
        box = boxes[id][name],
        other?(cell, box),
        asked?(params, id, name, drafts),
        reduce: socket do
      socket ->
        socket
        |> forget(:drafts, id, name)
        |> forget(:errors, id, name)
        |> update(:boxes, &put(&1, id, name, box(cell, box.round + 1)))
    end
  end

  defp asked?(%{"id" => id, "name" => name}, id, name, _drafts), do: true
  defp asked?(%{"id" => _another}, _id, _name, _drafts), do: false
  defp asked?(_all, id, name, drafts), do: is_nil(drafts[id][name])

  defp other?(%{value: value}, %{stands_for: before}), do: text(value) != before

  ## What was typed

  defp take(%{assigns: %{rows: rows}} = socket, params) do
    for %{id: id, cells: cells, record: record} <- rows,
        {name, %{value: value}} <- cells,
        new = typed(params, id, name),
        reduce: socket do
      socket -> type(socket, {id, name}, text(value), new, record)
    end
  end

  # The browser names the one cell a change is of; a save brings every cell on the screen.
  defp typed(%{"_target" => ["rows", id, name], "rows" => rows}, id, name),
    do: word(rows, id, name)

  defp typed(%{"_target" => ["rows" | _another]}, _id, _name), do: nil
  defp typed(params, id, name), do: word(params["rows"], id, name)

  defp word(%{} = rows, id, name) do
    case rows do
      %{^id => %{^name => word}} when is_binary(word) -> word
      _not_there -> nil
    end
  end

  defp word(_none, _id, _name), do: nil

  defp type(%{assigns: %{drafts: drafts, boxes: boxes}} = socket, {id, name}, now, new, record) do
    %{shows: shows} = box = boxes[id][name]

    cond do
      new == drafts[id][name] ->
        socket

      new == shows ->
        socket |> forget(:drafts, id, name) |> forget(:errors, id, name)

      new == now ->
        socket
        |> forget(:drafts, id, name)
        |> forget(:errors, id, name)
        |> update(:boxes, &put(&1, id, name, %{box | shows: new, stands_for: now}))

      true ->
        socket
        |> forget(:errors, id, name)
        |> update(:drafts, &put(&1, id, name, new))
        |> update(:names, &Map.put(&1, id, Parts.row_label(socket.assigns.table.options, record)))
    end
  end

  defp put(cells, id, name, value),
    do: Map.update(cells, id, %{name => value}, &Map.put(&1, name, value))

  defp forget(socket, key, id, name) do
    update(socket, key, fn cells -> without(cells, %{id => %{name => true}}) end)
  end

  defp without(cells, gone) do
    for {id, fields} <- cells,
        left = Map.drop(fields, Map.keys(gone[id] || %{})),
        left != %{},
        into: %{},
        do: {id, left}
  end

  defp text(value), do: to_string(value)

  ## What is wrong with it

  # A row out of sight cannot be typed over, so what was wrong with it still is.
  defp check(%{assigns: %{rows: rows, drafts: drafts, wrong: wrong, table: table}} = socket) do
    shown = Map.new(rows, &{&1.id, &1})
    hidden = for {id, words} <- wrong, not is_map_key(shown, id), into: %{}, do: {id, words}
    assign(socket, :wrong, Map.merge(hidden, wrong(edits(shown, drafts), table)))
  end

  defp settle(%{assigns: %{wrong: wrong, errors: errors}} = socket)
       when wrong == %{} and errors == %{},
       do: assign(socket, :pressed?, false)

  defp settle(socket), do: socket

  defp wrong(edits, %{options: %{check: {module, function}}, state: state}) do
    for %{record: %{id: id}} = edit <- edits,
        words = apply(module, function, [edit, state]),
        words != %{},
        into: %{},
        do: {text(id), words}
  end

  defp wrong(_edits, _table), do: %{}

  defp edits(rows, drafts) do
    for {id, fields} <- drafts,
        %{record: record, cells: cells} <- [rows[id]],
        changes = changes(cells, fields),
        changes != %{} do
      seen = for {name, %{value: value}} <- cells, into: %{}, do: {name, text(value)}
      %{record: record, changes: changes, seen: seen}
    end
  end

  defp changes(cells, fields) do
    for {name, new} <- fields,
        %{value: value} <- [cells[name]],
        new != text(value),
        into: %{},
        do: {name, new}
  end

  ## Saving

  defp save(%{assigns: %{drafts: drafts}} = socket) when drafts == %{}, do: socket

  # The records are read again as the person, in their store, and each change asked again of the cells
  # that record has for them now.
  defp save(%{assigns: %{drafts: drafts, boxes: boxes, table: table}} = socket) do
    now = again(table, Map.keys(drafts))
    gone = gone(drafts, now)
    left = without(drafts, gone)
    met = met(left, now, boxes)
    edits = edits(now, left)
    wrong = wrong(edits, table)

    socket
    |> assign(drafts: left, wrong: wrong, pressed?: true, saved?: false)
    |> update(:boxes, &meet(&1, met, now))
    |> keep(edits, gone, met, now)
  end

  defp again(%{state: state} = table, ids) do
    for record <- Gate.records(state, ids), row = row(table, record), into: %{}, do: {row.id, row}
  end

  defp keep(%{assigns: %{wrong: wrong}} = socket, _edits, gone, met, _now)
       when wrong != %{} or met != %{},
       do: assign(socket, :errors, Map.merge(gone, met))

  defp keep(%{assigns: %{drafts: drafts, table: table}} = socket, edits, gone, _met, now) do
    %{options: %{save: {module, function}}, state: state} = table
    refused = if edits == [], do: %{}, else: apply(module, function, [edits, state])

    saved =
      for %{record: %{id: id}, changes: changes} <- edits,
          map_size(changes) > map_size(refused[text(id)] || %{}),
          do: id

    if saved != [] do
      Live.touch(table.static.id, saved)
      send(self(), {:commerce_grid, :saved, saved})
    end

    left = Map.new(refused, fn {id, words} -> {id, Map.take(drafts[id], Map.keys(words))} end)
    kept = without(drafts, refused)
    later = again(table, saved)

    socket
    |> assign(drafts: left, errors: Map.merge(gone, refused), saved?: saved != [])
    |> update(:rows, fn rows -> Enum.map(rows, &redrawn(&1, later[&1.id])) end)
    |> update(:boxes, &stand(&1, kept, now, Map.merge(now, later)))
  end

  # The table reads its rows again by itself. Until then the cells on the screen say what was saved, and
  # a cell the screen has not, as one that is closed to the person, is not opened by that read.
  defp redrawn(row, nil), do: row

  defp redrawn(%{cells: cells} = row, %{cells: later}) do
    now = Map.new(cells, fn {name, cell} -> {name, cell && later[name]} end)
    %{row | cells: now}
  end

  # The box of a saved cell shows what was typed and stands for what the record says now. What the save
  # changed beside it, with nobody else in between, is drawn anew.
  defp stand(boxes, kept, now, later) do
    for {id, %{cells: cells}} <- later,
        {name, %{} = cell} <- cells,
        box = boxes[id][name],
        reduce: boxes do
      boxes -> put(boxes, id, name, stands(box, kept[id][name], now[id].cells[name], cell))
    end
  end

  defp stands(box, typed, _before, cell) when is_binary(typed),
    do: %{box | shows: typed, stands_for: text(cell.value)}

  defp stands(box, nil, before, cell) do
    if other?(cell, box) and not other?(before, box), do: box(cell, box.round + 1), else: box
  end

  # A cell the person had when they typed and has no more: the record moved, or was closed to them.
  defp gone(drafts, now) do
    for {id, fields} <- drafts,
        cells = (now[id] || %{cells: %{}}).cells,
        lost = for({name, _new} <- fields, is_nil(cells[name]), do: name),
        lost != [],
        into: %{},
        do: {id, Map.new(lost, &{&1, gettext("You cannot change this any more")})}
  end

  # A cell somebody changed since the typing into it began, to something else than what was typed.
  defp met(drafts, now, boxes) do
    for {id, fields} <- drafts,
        words =
          for(
            {name, new} <- fields,
            cell = now[id].cells[name],
            text(cell.value) not in [boxes[id][name].stands_for, new],
            into: %{},
            do: {name, meanwhile(shown(cell))}
          ),
        words != %{},
        into: %{},
        do: {id, words}
  end

  defp meet(boxes, met, now) do
    for {id, words} <- met, {name, _words} <- words, reduce: boxes do
      boxes ->
        %{value: value} = now[id].cells[name]
        put(boxes, id, name, %{boxes[id][name] | stands_for: text(value)})
    end
  end

  defp shown(%{options: [_one | _more] = options, value: value}) do
    Enum.find_value(options, text(value), fn {label, one} -> text(one) == text(value) && label end)
  end

  defp shown(%{value: value}), do: text(value)

  # What the cell is now, when its box says something older.
  defp newer(cell, box) do
    if other?(cell, box), do: cell |> shown() |> now_words()
  end

  defp now_words(""), do: gettext("Now it is empty.")
  defp now_words(value), do: gettext("Now it is {$value}.", value: value)

  defp meanwhile(""), do: gettext("Somebody emptied this meanwhile. Save again to keep yours.")

  defp meanwhile(value) do
    gettext("Somebody changed this to “{$value}” meanwhile. Save again to keep yours.",
      value: value
    )
  end

  @impl true
  def render(assigns) do
    assigns =
      assign(assigns,
        count: cells(assigns.drafts),
        look: look(assigns),
        hidden: hidden(assigns),
        newer: newer(assigns),
        leave: leave(assigns),
        shown?: Parts.shown(assigns.table) == :rows,
        open?: Gate.opens?(assigns.table.static, assigns.table.state, :edit_cells)
      )

    ~H"""
    <div>
      <form
        id={@id}
        phx-change="change"
        phx-submit="save"
        phx-target={@myself}
        data-testid={@table.testid <> "-grid"}
      >
        <div
          :if={@open?}
          class={[
            "sticky top-2 z-[5] mx-5 mb-3 flex flex-wrap items-center gap-2.5 rounded-xl py-[9px] ps-4 pe-2.5 text-white max-[980px]:mx-0",
            Components.dark_block()
          ]}
          data-testid={@table.testid <> "-grid-bar"}
        >
          <Components.glyph name="grid" size={15} class="text-[#b8b5f2]" />
          <span class="text-[13px] font-bold">
            {Parts.words(@table.options[:grid_title]) || gettext("Editing in a grid")}
          </span>
          <span
            class="text-xs font-medium text-[#b9b7c0]"
            role="status"
            data-testid={@table.testid <> "-grid-count"}
          >
            {said([changes_words(@count), hidden_words(@hidden), !@pressed? && fix_words(@look)])}
          </span>
          <button
            :if={@newer > 0}
            type="button"
            phx-click="show"
            phx-target={@myself}
            class="cursor-pointer border-0 bg-transparent p-0 text-xs font-bold text-[#cfcdf7] underline max-[640px]:min-h-11"
            data-testid={@table.testid <> "-grid-show"}
          >
            {newer_words(@newer)}
          </button>
          <span class="flex-1"></span>
          <button
            type="button"
            phx-click={(@count == 0 && @leave) || JS.push("leave", target: @myself)}
            class="h-8 cursor-pointer rounded-[9px] border border-[#3a3940] bg-[#26252b] px-3 text-xs font-bold text-white max-[640px]:h-11"
            data-testid={@table.testid <> "-grid-cancel"}
          >
            {(@count == 0 && gettext("Close the grid")) || gettext("Cancel")}
          </button>
          <button
            type="submit"
            aria-disabled={@count == 0 && "true"}
            class="h-8 cursor-pointer rounded-[9px] border-0 bg-[#5b57d6] px-3.5 text-xs font-extrabold text-white aria-disabled:cursor-default aria-disabled:opacity-50 max-[640px]:h-11"
            data-testid={@table.testid <> "-grid-save"}
          >
            {Parts.words(@table.options[:save_label]) || save_words(@count)}
          </button>
          <p
            :if={@pressed? and @look > 0}
            role="alert"
            class="m-0 basis-full pb-1 text-xs leading-[1.5] font-semibold text-[#f3b9c6] [overflow-wrap:anywhere]"
            data-testid={@table.testid <> "-grid-look"}
          >
            {look_words(@look)} {first_words(first(assigns, @names))}
            <span :if={!@saved?}>{gettext("Nothing is saved yet.")}</span>
          </p>
        </div>
        <Parts.sheet table={@table} class={!@shown? && "hidden"}>
          <Parts.head table={@table} />
          <div role="rowgroup">
            <div
              :for={row <- @rows}
              id={"#{@id}-#{row.id}"}
              role="row"
              class="grid items-center gap-3 border-b border-[#f0efea] px-5 py-2 text-[13px] font-semibold text-[#17161a] max-[980px]:mb-2.5 max-[980px]:grid-cols-2! max-[980px]:rounded-2xl max-[980px]:border max-[980px]:border-[#ecebe6] max-[980px]:bg-white max-[980px]:p-3.5"
              style={Parts.tracks(@table)}
              data-testid={@table.testid <> "-row"}
            >
              <div
                :for={{column, at} <- Enum.with_index(@table.columns)}
                role="cell"
                class={[
                  "min-w-0 max-[980px]:text-start",
                  Parts.align(column),
                  at == 0 && "max-[980px]:col-span-2"
                ]}
              >
                <span
                  :if={at > 0 and is_nil(row.cells[to_string(column.name)])}
                  class="hidden text-[10.5px] font-bold text-[#6f6d68] max-[980px]:block"
                  aria-hidden="true"
                >
                  {Parts.column_label(column)}
                </span>
                <Shared.render_cell
                  :if={is_nil(row.cells[to_string(column.name)])}
                  column={column}
                  record={row.record}
                  static={@table.static}
                  state={@table.state}
                />
                <.cell
                  :if={row.cells[to_string(column.name)]}
                  ui={@table.static.ui_adapter}
                  id={"#{@id}-#{row.id}-#{column.name}"}
                  row={row.id}
                  field={to_string(column.name)}
                  target={@myself}
                  name={"rows[#{row.id}][#{column.name}]"}
                  label={Parts.column_label(column)}
                  of={Parts.row_label(@table.options, row.record)}
                  cell={row.cells[to_string(column.name)]}
                  draft={get_in(@drafts, [row.id, to_string(column.name)])}
                  box={@boxes[row.id][to_string(column.name)]}
                  error={get_in(@errors, [row.id, to_string(column.name)])}
                  wrong={get_in(@wrong, [row.id, to_string(column.name)])}
                  pressed?={@pressed?}
                  testid={"#{@table.testid}-cell-#{column.name}"}
                />
              </div>
              <div
                :for={part <- @table.parts.columns_place}
                role="cell"
                class="min-w-0"
                data-testid={@table.testid <> "-part"}
              >
                <PageParts.part
                  part={part}
                  id={"#{@id}-#{row.id}-#{part.key}"}
                  record={row.record}
                  context={Slots.context(@table.state.current_user)}
                />
              </div>
            </div>
          </div>
        </Parts.sheet>
      </form>
      <Leaving.guard id={@id <> "-leaving"} armed={@count > 0} />
      <Leaving.window
        :if={@leaving?}
        id={@id <> "-question"}
        ui={@table.static.ui_adapter}
        on_leave={JS.push("cancel", target: @myself) |> JS.concat(@leave || %JS{})}
        on_stay={JS.push("stay", target: @myself)}
      />
    </div>
    """
  end

  attr(:ui, :atom, required: true)
  attr(:id, :string, required: true)
  attr(:name, :string, required: true)
  attr(:label, :string, required: true)
  attr(:of, :string, required: true)
  attr(:cell, :map, required: true)
  attr(:draft, :string, default: nil)
  attr(:box, :map, required: true)
  attr(:row, :string, required: true)
  attr(:field, :string, required: true)
  attr(:target, :any, required: true)
  attr(:error, :string, default: nil)
  attr(:wrong, :string, default: nil)
  attr(:pressed?, :boolean, default: false)
  attr(:testid, :string, required: true)

  # What a check found wrong while the person still types waits, hidden, until they leave the cell.
  defp cell(assigns) do
    assigns =
      assign(assigns,
        words: assigns.error || assigns.wrong,
        newer: newer(assigns.cell, assigns.box),
        waits?: is_nil(assigns.error) and not assigns.pressed?
      )

    ~H"""
    <div data-testid={@testid} data-changed={@draft && "true"}>
      <label class="group/cell block">
        <span class="sr-only max-[980px]:not-sr-only max-[980px]:mb-1 max-[980px]:block max-[980px]:text-[10.5px] max-[980px]:font-bold max-[980px]:text-[#6f6d68]">
          {@label}<span class="sr-only">, {@of}</span>
        </span>
        <.dynamic_component
          module={@ui}
          function={input(@cell[:type])}
          id={"#{@id}-#{@box.round}"}
          name={@name}
          value={@draft || @box.shows}
          options={@cell[:options]}
          placeholder={@cell[:placeholder]}
          prompt={nil}
          min={@cell[:min]}
          step={@cell[:step] || "any"}
          class={input_class(@draft, @words, @waits?)}
          aria_invalid={@words && "true"}
          phx_debounce={200}
        />
        <span
          :if={@words}
          role="alert"
          class={[
            "mt-1 block text-[11px] font-semibold text-[#a53a52]",
            @waits? && "group-focus-within/cell:hidden"
          ]}
          data-testid={@testid <> "-error"}
        >
          {@words}
        </span>
        <span :if={@cell[:note] && !@words} class="mt-1 block text-[11px] font-medium text-[#6f6d68]">
          {@cell.note}
        </span>
      </label>
      <p
        :if={@newer}
        class="m-0 mt-1 text-[11px] leading-[1.45] font-semibold text-[#8a5a12]"
        data-testid={@testid <> "-newer"}
      >
        <span role="status">{@newer}</span>
        <button
          type="button"
          phx-click="show"
          phx-value-id={@row}
          phx-value-name={@field}
          phx-target={@target}
          class="cursor-pointer border-0 bg-transparent p-0 font-bold text-[#4f4bcc] underline max-[640px]:min-h-11"
        >
          {gettext("Show it")}<span class="sr-only">, {@label}, {@of}</span>
        </button>
      </p>
    </div>
    """
  end

  defp input(:select), do: :select
  defp input(:number), do: :number_input
  defp input(_text), do: :text_input

  defp input_class(nil, nil, _waits?), do: @input <> " border-[#e4e2dc] bg-white"
  defp input_class(_draft, nil, _waits?), do: @input <> " border-[#5b57d6] bg-[#f2f1fc]"
  defp input_class(_draft, _words, false), do: @input <> " border-[#c8546d] bg-[#fdeef1]"

  defp input_class(_draft, _words, true),
    do: @input <> " bg-[#f2f1fc] not-focus:border-[#c8546d] not-focus:bg-[#fdeef1]"

  defp leave(%{table: %{options: options, state: state} = table}) do
    closed(options[:close], state) || switch(back(table), table)
  end

  defp closed({module, function}, state), do: apply(module, function, [state])
  defp closed(nil, _state), do: nil

  defp switch(nil, _table), do: nil

  defp switch(template, table),
    do: JS.push("switch_template", value: %{template: template.name()}, target: table.myself)

  defp back(%{static: static, options: options}) do
    Enum.find(static.switchable_templates || [], &(&1.name() != options[:edit_template]))
  end

  defp cells(fields), do: Enum.sum_by(fields, fn {_id, names} -> map_size(names) end)

  defp hidden(%{drafts: drafts, rows: rows}),
    do: drafts |> Map.drop(Enum.map(rows, & &1.id)) |> cells()

  # How many boxes nobody typed into say something older than their record.
  defp newer(%{rows: rows, boxes: boxes, drafts: drafts}) do
    Enum.sum_by(rows, fn %{id: id, cells: cells} ->
      Enum.count(cells, fn {name, cell} ->
        is_map(cell) and is_nil(drafts[id][name]) and other?(cell, boxes[id][name])
      end)
    end)
  end

  defp look(%{wrong: wrong, errors: errors}), do: wrong |> over(errors) |> cells()

  defp over(wrong, errors),
    do: Map.merge(wrong, errors, fn _id, one, two -> Map.merge(one, two) end)

  # The first cell that needs a look, in the order of the screen, and then those out of sight.
  defp first(%{wrong: wrong, errors: errors, rows: rows, table: %{columns: columns}}, names) do
    words = over(wrong, errors)
    ids = Enum.map(rows, & &1.id)

    Enum.find_value(ids ++ (Map.keys(words) -- ids), fn id ->
      Enum.find_value(columns, fn column ->
        said = words[id][to_string(column.name)]
        said && {names[id], Parts.column_label(column), said}
      end)
    end)
  end

  defp first_words({row, column, words}) do
    gettext("The first: {$row}, {$column}: {$words}.",
      row: row,
      column: column,
      words: String.trim_trailing(words, ".")
    )
  end

  defp first_words(nil), do: nil

  defp said(words), do: words |> Enum.filter(&is_binary/1) |> Enum.join(" · ")

  defp hidden_words(0), do: nil
  defp hidden_words(count), do: gettext("{$count} out of sight", count: count)

  defp newer_words(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{Show the {$count} that changed meanwhile}}\n* {{Show the {$count} that changed meanwhile}}",
      count: count
    )
  end

  defp fix_words(0), do: nil
  defp fix_words(count), do: gettext("{$count} to fix", count: count)

  defp look_words(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} cell needs a look.}}\n* {{{$count} cells need a look.}}",
      count: count
    )
  end

  defp changes_words(0), do: gettext("Nothing changed yet")

  defp changes_words(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} cell changed}}\n* {{{$count} cells changed}}",
        count: count
      )

  defp save_words(0), do: gettext("Save")

  defp save_words(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{Save {$count} change}}\n* {{Save {$count} changes}}",
        count: count
      )
end
