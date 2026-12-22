# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.EditGrid.Sheet do
  @moduledoc """
  The cells of `MishkaCommerceWeb.Templates.EditGrid` and what was typed into them, until it is saved.
  A cell typed back to its first value is no change any more. After a save the page is told
  `{:commerce_grid, :saved, ids}`, with the ids of the records that were kept.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaGervaz.Helpers, only: [dynamic_component: 1]
  import MishkaGervaz.Table.Behaviours.Template, only: [get_cell_value: 2]

  alias MishkaCmsCoreWeb.Live.Admin.PageParts
  alias MishkaCommerceWeb.{Components, Slots}
  alias MishkaCommerceWeb.Templates.{Gate, Parts}
  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Table.Web.Live
  alias Phoenix.LiveView.JS

  @input "h-8 w-full rounded-lg border px-2 text-xs font-semibold text-[#17161a] outline-none focus:border-[#5b57d6] max-[640px]:h-11"

  @impl true
  def mount(socket), do: {:ok, assign(socket, drafts: %{}, errors: %{}, seen: %{})}

  @impl true
  def update(%{table: table, records: records} = assigns, socket) do
    rows = Enum.map(records, &row(table, &1))
    {:ok, socket |> assign(assigns) |> assign(:rows, rows)}
  end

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
  def handle_event("change", params, socket) do
    %{rows: rows, errors: errors, seen: seen} = socket.assigns
    drafts = drafts(rows, params["rows"])

    {:noreply,
     assign(socket,
       drafts: drafts,
       errors: still(errors, drafts),
       seen: seen(seen, drafts, rows)
     )}
  end

  def handle_event("save", params, %{assigns: %{rows: rows, table: table}} = socket) do
    drafts = drafts(rows, params["rows"])
    {:noreply, socket |> update(:seen, &seen(&1, drafts, rows)) |> save(drafts, table)}
  end

  def handle_event("cancel", _params, socket),
    do: {:noreply, assign(socket, drafts: %{}, errors: %{}, seen: %{})}

  defp save(socket, drafts, _table) when drafts == %{}, do: assign(socket, :drafts, %{})

  # The records are read again as the person, in their store, and each change asked again of the cells
  # that record has for them now.
  defp save(socket, drafts, %{options: %{save: {module, function}}, state: state} = table) do
    edits =
      for record <- Gate.records(state, Map.keys(drafts)),
          %{id: id, cells: cells} = row(table, record),
          changes = changed(cells, drafts[id]),
          changes != %{},
          do: %{record: record, changes: changes, seen: socket.assigns.seen[id]}

    answered = apply(module, function, [edits, state])
    errors = Map.merge(refused(drafts, edits), answered)
    left = Map.new(errors, fn {id, fields} -> {id, Map.take(drafts[id], Map.keys(fields))} end)

    saved =
      for %{record: %{id: id}, changes: c} <- edits,
          map_size(c) > map_size(answered[to_string(id)] || %{}),
          do: id

    if saved != [] do
      Live.touch(table.static.id, saved)
      send(self(), {:commerce_grid, :saved, saved})
    end

    assign(socket,
      drafts: left,
      errors: errors,
      seen: Map.take(socket.assigns.seen, Map.keys(left))
    )
  end

  # What stood in a row's cells as its first letter was typed: the row may change under the person's hands.
  defp seen(seen, drafts, rows) do
    for %{id: id, cells: cells} <- rows, is_map_key(drafts, id), into: %{} do
      {id, seen[id] || for({name, %{value: value}} <- cells, into: %{}, do: {name, value})}
    end
  end

  # A cell the person had when they typed and has no more: the record moved, or was closed to them.
  defp refused(drafts, edits) do
    asked = Map.new(edits, &{to_string(&1.record.id), &1.changes})

    for {id, fields} <- drafts,
        gone = Map.drop(fields, Map.keys(asked[id] || %{})),
        gone != %{},
        into: %{} do
      {id,
       Map.new(gone, fn {name, _new} -> {name, gettext("You cannot change this any more")} end)}
    end
  end

  defp drafts(rows, typed) do
    for %{id: id, cells: cells} <- rows,
        changed = changed(cells, fields(typed, id)),
        changed != %{},
        into: %{},
        do: {id, changed}
  end

  defp fields(%{} = typed, id) when is_map(:erlang.map_get(id, typed)), do: typed[id]
  defp fields(_typed, _id), do: %{}

  defp changed(cells, typed) do
    for {name, %{value: value}} <- cells,
        new = typed[name],
        is_binary(new),
        new != to_string(value),
        into: %{} do
      {name, new}
    end
  end

  defp still(errors, drafts) do
    for {id, fields} <- errors,
        kept = Map.take(fields, Map.keys(drafts[id] || %{})),
        kept != %{},
        into: %{} do
      {id, kept}
    end
  end

  @impl true
  def render(assigns) do
    assigns =
      assign(assigns,
        count: Enum.sum_by(assigns.drafts, fn {_id, fields} -> map_size(fields) end),
        leave: leave(assigns),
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
          <span class="text-xs font-medium text-[#b9b7c0]" role="status">{changes_words(@count)}</span>
          <span class="flex-1"></span>
          <button
            type="button"
            phx-click={(@count == 0 && @leave) || JS.push("cancel", target: @myself)}
            class="h-8 cursor-pointer rounded-[9px] border border-[#3a3940] bg-[#26252b] px-3 text-xs font-bold text-white max-[640px]:h-11"
            data-testid={@table.testid <> "-grid-cancel"}
          >
            {(@count == 0 && gettext("Close the grid")) || gettext("Cancel")}
          </button>
          <button
            type="submit"
            disabled={@count == 0}
            class="h-8 cursor-pointer rounded-[9px] border-0 bg-[#5b57d6] px-3.5 text-xs font-extrabold text-white disabled:cursor-default disabled:opacity-50 max-[640px]:h-11"
            data-testid={@table.testid <> "-grid-save"}
          >
            {Parts.words(@table.options[:save_label]) || save_words(@count)}
          </button>
        </div>
        <Parts.sheet table={@table}>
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
                  name={"rows[#{row.id}][#{column.name}]"}
                  label={Parts.column_label(column)}
                  of={Parts.row_label(@table.options, row.record)}
                  cell={row.cells[to_string(column.name)]}
                  draft={get_in(@drafts, [row.id, to_string(column.name)])}
                  error={get_in(@errors, [row.id, to_string(column.name)])}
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
  attr(:error, :string, default: nil)
  attr(:testid, :string, required: true)

  defp cell(assigns) do
    ~H"""
    <label class="block" data-testid={@testid} data-changed={@draft && "true"}>
      <span class="sr-only max-[980px]:not-sr-only max-[980px]:mb-1 max-[980px]:block max-[980px]:text-[10.5px] max-[980px]:font-bold max-[980px]:text-[#6f6d68]">
        {@label}<span class="sr-only">, {@of}</span>
      </span>
      <.dynamic_component
        module={@ui}
        function={input(@cell[:type])}
        id={@id}
        name={@name}
        value={@draft || @cell.value}
        options={@cell[:options]}
        placeholder={@cell[:placeholder]}
        prompt={nil}
        min={@cell[:min]}
        step={@cell[:step] || "any"}
        class={input_class(@draft, @error)}
        phx_debounce={200}
      />
      <span
        :if={@error}
        role="alert"
        class="mt-1 block text-[11px] font-semibold text-[#a53a52]"
        data-testid={@testid <> "-error"}
      >
        {@error}
      </span>
      <span :if={@cell[:note] && !@error} class="mt-1 block text-[11px] font-medium text-[#6f6d68]">
        {@cell.note}
      </span>
    </label>
    """
  end

  defp input(:select), do: :select
  defp input(:number), do: :number_input
  defp input(_text), do: :text_input

  defp input_class(_draft, error) when is_binary(error),
    do: @input <> " border-[#c8546d] bg-[#fdeef1]"

  defp input_class(nil, nil), do: @input <> " border-[#e4e2dc] bg-white"
  defp input_class(_draft, nil), do: @input <> " border-[#5b57d6] bg-[#f2f1fc]"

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
