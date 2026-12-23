# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.MiniRows do
  @moduledoc """
  A short list inside a card of a page: no filters, ticks or foot, the same columns as
  `MishkaCommerceWeb.Templates.Rows`. The card's title and its "See all" link are the page's
  (`MishkaCommerceWeb.Components.card/1`).

  `head: false` in its `template_options` leaves the names of the columns out, for a log that reads as sentences.

  A log that goes on names its `more:`, the words of the button that reads the next rows, and gets a foot with it.

  `first: {module, function}` puts a small box in place of the tall empty state, with the words of what to write first
  and the form it opens (`MishkaCommerceWeb.Shared.FormWindow`): `%{text: "Press to add a note.", window: "note-form"}`.

  For the small tables of one order, product, customer, zone, discount and collection, webhook
  deliveries, tax registrations, languages and currencies, bills and a plugin's runs.
  """

  use MishkaCmsCoreWeb.TableTemplate

  table_template do
    features [:sort]
  end

  alias MishkaCommerceWeb.Templates.Parts

  @impl true
  def name, do: :commerce_mini_rows

  @impl true
  def label, do: gettext("Short table")

  @impl true
  def icon, do: "hero-bars-3"

  @impl true
  def description, do: gettext("A few rows inside a card")

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :table, table(assigns))

    ~H"""
    <div id={@static.id}>
      <Parts.list table={@table} surface={false} filters={false}>
        <Parts.sheet table={@table}>
          <Parts.head :if={@table.options[:head] != false} table={@table} />
          <div id={"#{@static.id}-rows"} role="rowgroup" phx-update="stream">
            <Parts.row
              :for={{id, record} <- @stream}
              id={id}
              table={@table}
              record={record}
              class="min-[981px]:last:border-b-0"
            />
          </div>
        </Parts.sheet>
      </Parts.list>
    </div>
    """
  end

  defp table(assigns) do
    table = Parts.prepare(assigns)
    options = Map.merge(%{min_width: 420, dense: true}, table.options)
    Map.merge(table, %{options: options, ticks?: false, foot?: options[:more] != nil})
  end

  @impl true
  def render_item(assigns) do
    assigns = assign(assigns, :table, table(assigns))

    ~H"""
    <Parts.row id={@id} table={@table} record={@record} />
    """
  end

  @impl true
  def render_loading(assigns), do: Parts.loading(assigns)
end
