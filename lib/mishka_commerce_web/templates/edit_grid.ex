# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.EditGrid do
  @moduledoc """
  Many rows edited at once in their own columns, saved together: the products grid, the shelf numbers
  and "low from" of Stock, its count mode, and the prices of a product's variants.

  A column is an input when its `ui` says so, and stays text otherwise:

      column :price do
        ui do
          width "110px"
          extra %{edit: {MishkaCommerceWeb.Product.Table, :price_cell}}
        end
      end

  `edit` is a map or `{module, function}` given the record and the table's state, which gives the map,
  or nothing for a cell this record keeps fixed:

      %{type: :number | :text | :select, value: "8.40", options: [{"Live", "live"}],
        min: 0, step: "0.01", note: "2 held"}

  Who may type is the row action `:edit_cells` of the resource (`MishkaCommerceWeb.Templates.Gate`), for
  each record; without it, or for a person it is closed to, every cell is text and nothing is saved:

      action :edit_cells do
        type :event
        event "edit_cells"
        restricted true
      end

  `template_options save: {module, function}` keeps the changes. It is given
  `[%{record: record, changes: %{"price" => "9.00"}, seen: %{"price" => "8.40"}}]` and the table's state: each
  record read again in the person's own store, with changes of cells they may type in alone, and `seen`, what the
  row's cells said when the typing began, which is what they say now: a cell somebody changed meanwhile is told to the person
  first, and is given only when they save again. It runs the resource's action as
  that person (`state.current_user`), and gives back the cells that were not kept with the words of why,
  `%{record id => %{"price" => "…"}}`, an empty map when all were. Those stay marked, the others are read
  again.

  `check: {module, function}` says what is wrong with a row before anything is saved: given one of those maps and the state,
  the cells that cannot be saved with why, or an empty map. It is asked as each cell is left, and before a save, which saves
  nothing while one is wrong. It reads nothing and is quick.

  What was typed stays while a filter takes its row out of sight, and is saved with the rest. Leaving with changes is asked
  first; a page with a grid attaches `MishkaCommerceWeb.Templates.EditGrid.Leaving.attach/1` for the links around it.

  `grid_title` heads the bar, a text or `{module, function}` of the table's state, and `save_label` names its button.
  `changes_label` says how many cells were typed over, given their number, and `close_label` names the button that closes a
  grid with none.

  Its resource says `keep_loaded_records true`. As one of the page's `switchable_templates` it is reached
  by "Edit in a grid" (`edit_template: :commerce_edit_grid`), and Cancel goes back to the first other one. A
  page that opened the grid itself gives `close: {module, function}`, which makes from the table's state what the
  close button runs, a `Phoenix.LiveView.JS`, or nothing for the first other one.
  """

  use MishkaCmsCoreWeb.TableTemplate

  table_template do
    features [:filter, :paginate]
  end

  alias MishkaCommerceWeb.Templates.EditGrid.Sheet
  alias MishkaCommerceWeb.Templates.Parts

  @impl true
  def name, do: :commerce_edit_grid

  @impl true
  def label, do: gettext("Edit in a grid")

  @impl true
  def icon, do: "hero-table-cells"

  @impl true
  def description, do: gettext("Many rows edited at once")

  @impl true
  def render(assigns) do
    table = %{Parts.prepare(assigns) | ticks?: false, actions?: false}
    assigns = assign(assigns, :table, table)

    ~H"""
    <div id={@static.id}>
      <Parts.list table={@table} surface={Parts.surface?(@table, true)} keep>
        <.live_component
          module={Sheet}
          id={"#{@static.id}-sheet"}
          table={@table}
          records={@state.loaded_records}
        />
      </Parts.list>
    </div>
    """
  end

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
