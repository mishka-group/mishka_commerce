# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Gallery do
  @moduledoc """
  The records of a page as cards, each drawn by the card component `template_options card:` names,
  from the map its `entry:` makes of the record (`MishkaCommerceWeb.Templates.Parts`):

      template_options card: MishkaCommerceWeb.Templates.Cards.ProductCard,
                       entry: {MishkaCommerceWeb.Product.Table, :card},
                       card_width: 214

  `card_width` is the least width of a card in pixels, 300 when not said; `columns: 1` puts every card on
  a line of its own, `gap: 8` is the pixels between two, 14 when not said, and `plain: true` leaves out the frame,
  for lines inside a card of the page. The card carries the record's own buttons (the resource's row actions), and opens
  what its `row` block names. A card component is any module with `card/1`, given `id`, `entry`,
  `record` and `table`. It puts `id` on its one root element: a row read again in place
  (`MishkaGervaz.Table.Web.Live.touch/3`) then keeps the card, and the keyboard stays on the button or switch in it.

  For the products gallery, Collections, Payments, Extend, shipping zones and couriers, and Stores.
  """

  use MishkaCmsCoreWeb.TableTemplate

  table_template do
    features [:filter, :select, :bulk_actions, :paginate]
  end

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.{Gate, Parts}

  @impl true
  def name, do: :commerce_gallery

  @impl true
  def label, do: gettext("Grid")

  @impl true
  def icon, do: "hero-squares-2x2"

  @impl true
  def description, do: gettext("One card a row")

  @impl true
  def render(assigns) do
    table = Parts.prepare(assigns)
    surface? = Parts.surface?(table, false)
    assigns = assign(assigns, table: table, surface?: surface?)

    ~H"""
    <div id={@static.id}>
      <Parts.list table={@table} surface={@surface?}>
        <div
          id={"#{@static.id}-rows"}
          role="list"
          phx-update="stream"
          class={["grid", @surface? && "px-5 pt-1 pb-4 max-[980px]:px-0"]}
          style={grid(@table.options)}
        >
          <.item :for={{id, record} <- @stream} id={id} table={@table} record={record} />
        </div>
      </Parts.list>
    </div>
    """
  end

  defp grid(options),
    do: "gap: #{options[:gap] || 14}px; grid-template-columns: #{columns(options)}"

  defp columns(%{columns: 1}), do: "minmax(0,1fr)"

  defp columns(options),
    do: "repeat(auto-fill,minmax(min(#{options[:card_width] || 300}px,100%),1fr))"

  attr(:id, :string, required: true)
  attr(:table, :map, required: true)
  attr(:record, :any, required: true)

  defp item(assigns) do
    %{table: %{options: options, state: state}} = assigns
    record = Gate.open(assigns.record)

    assigns =
      assign(assigns,
        record: record,
        card: Map.fetch!(options, :card),
        entry: Parts.entry(options, record, state)
      )

    ~H"""
    <article
      id={@id}
      role="listitem"
      class={[
        "gervaz-row relative min-w-0 has-[.gervaz-row-checkbox:checked]:border-[#5b57d6]",
        !@table.options[:plain] && ["mk-card overflow-hidden", Components.surface()]
      ]}
      data-testid={@table.testid <> "-card"}
    >
      <Parts.open_link table={@table} record={@record} />
      <span :if={@table.ticks?} id={"#{@id}-tick"} class="absolute start-3 top-3 z-[2]">
        <Parts.record_tick table={@table} record={@record} />
      </span>
      {@card.card(%{
        __changed__: nil,
        id: @id <> "-card",
        entry: @entry,
        record: @record,
        table: @table
      })}
    </article>
    """
  end

  @impl true
  def render_item(assigns) do
    assigns = assign(assigns, :table, Parts.prepare(assigns))

    ~H"""
    <.item id={@id} table={@table} record={@record} />
    """
  end

  @impl true
  def render_loading(assigns), do: Parts.loading(assigns)
end
