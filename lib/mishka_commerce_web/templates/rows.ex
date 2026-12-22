# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Rows do
  @moduledoc """
  The list of a Commerce page: its views, tabs and filters, a dark bar for the picked rows, one line a
  record in the resource's own columns, and a foot. Under 980px each line is a card. The options it
  takes, and where a column goes on a phone, are in `MishkaCommerceWeb.Templates.Parts`.

  For Orders, Products, Stock, Returns, Customers, Segments, Discounts, Abandoned carts, Payouts,
  Custom fields, Rules, Developers, Stores and the table of every report.
  """

  use MishkaCmsCoreWeb.TableTemplate

  table_template do
    features [:filter, :sort, :select, :bulk_actions, :paginate]
  end

  alias MishkaCommerceWeb.Templates.Parts

  @impl true
  def name, do: :commerce_rows

  @impl true
  def label, do: gettext("Table")

  @impl true
  def icon, do: "hero-bars-3"

  @impl true
  def description, do: gettext("One line a row, in columns")

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :table, Parts.prepare(assigns))

    ~H"""
    <div id={@static.id}>
      <Parts.list table={@table} surface={Parts.surface?(@table, true)}>
        <Parts.sheet table={@table}>
          <Parts.head table={@table} />
          <div id={"#{@static.id}-rows"} role="rowgroup" phx-update="stream">
            <Parts.row :for={{id, record} <- @stream} id={id} table={@table} record={record} />
          </div>
        </Parts.sheet>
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
