# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Stream do
  @moduledoc """
  What happened, newest first: the live feed of Live view, and "What happened" on one order, product
  or customer and in the stock log. `template_options entry: {module, function}` makes, from a record:

      %{icon: "cart", tone: :ok, title: "Order #1042 was placed", note: "Kiln & Co.",
        kind: "Orders", amount: "$84.00", at: "12:04:11", at_full: ~U[…]}

  `look: :feed` draws one tight line a row with its kind and amount; without it, a timeline of round
  marks on a line. A row that comes in while the list is open wears a lavender ground that fades.
  """

  use MishkaCmsCoreWeb.TableTemplate

  table_template do
    features [:filter, :paginate]
  end

  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Templates.{Gate, Parts}
  alias MishkaGervaz.Table.Templates.Shared

  @impl true
  def name, do: :commerce_stream

  @impl true
  def label, do: gettext("What happened")

  @impl true
  def icon, do: "hero-clock"

  @impl true
  def description, do: gettext("Newest first, one line each")

  @impl true
  def render(assigns) do
    table = Parts.prepare(assigns)
    assigns = assign(assigns, table: table, feed?: table.options[:look] == :feed)

    ~H"""
    <div id={@static.id}>
      <Parts.list table={@table} surface={@feed?} filters={@feed?}>
        <ol
          id={"#{@static.id}-rows"}
          phx-update="stream"
          class={["m-0 list-none p-0", !@feed? && "px-1 py-1"]}
        >
          <.item :for={{id, record} <- @stream} id={id} table={@table} record={record} />
        </ol>
      </Parts.list>
    </div>
    """
  end

  attr(:id, :string, required: true)
  attr(:table, :map, required: true)
  attr(:record, :any, required: true)

  defp item(%{table: %{options: %{look: :feed}}} = assigns) do
    assigns = with_entry(assigns)

    ~H"""
    <li
      id={@id}
      class={[
        "mk-row relative grid grid-cols-[62px_104px_minmax(0,1fr)_auto_auto] items-center gap-3 overflow-hidden border-b border-[#f0efea] px-5 py-2",
        "max-[640px]:mb-2 max-[640px]:grid-cols-[minmax(0,1fr)_auto] max-[640px]:rounded-xl max-[640px]:border max-[640px]:border-[#ecebe6] max-[640px]:bg-white max-[640px]:p-3 max-[640px]:ps-4",
        Shared.arrived?(@record) && "mk-new"
      ]}
      data-testid={@table.testid <> "-row"}
    >
      <span aria-hidden="true" class={["absolute inset-y-0 start-0 w-[3px]", @tone.dot]}></span>
      <Parts.open_link table={@table} record={@record} />
      <time
        datetime={iso(@entry[:at_full])}
        class={["text-[10.5px] text-[#6f6d68] max-[640px]:order-3", Components.mono_font()]}
      >
        {@entry.at}
      </time>
      <span class="max-[640px]:order-4 max-[640px]:justify-self-end">
        <Components.chip :if={@entry[:kind]} icon={@entry[:icon]}>{@entry.kind}</Components.chip>
      </span>
      <span class="min-w-0 max-[640px]:order-1">
        <span class="line-clamp-2 text-xs font-semibold text-[#17161a]">{@entry.title}</span>
        <span
          :if={@entry[:note]}
          class="block truncate text-[11px] font-medium text-[#6f6d68] max-[980px]:whitespace-normal"
        >
          {@entry.note}
        </span>
      </span>
      <span class={[
        "text-end text-[11px] font-bold text-[#17161a] max-[640px]:order-2",
        Components.mono_font()
      ]}>
        {@entry[:amount]}
      </span>
      <Parts.row_buttons
        :if={@table.actions?}
        table={@table}
        record={@record}
        class="max-[640px]:order-5"
      />
    </li>
    """
  end

  defp item(assigns) do
    assigns = with_entry(assigns)

    ~H"""
    <li
      id={@id}
      class={["group relative", Shared.arrived?(@record) && "mk-new"]}
      data-testid={@table.testid <> "-row"}
    >
      <Parts.open_link table={@table} record={@record} />
      <Components.timeline_row
        title={@entry.title}
        icon={@entry[:icon] || "dots"}
        tone={@entry[:tone] || :mute}
        note={@entry[:note]}
        at={@entry.at}
      />
    </li>
    """
  end

  defp with_entry(%{table: %{options: options, state: state}, record: record} = assigns) do
    entry = Parts.entry(options, record, state)

    assign(assigns,
      record: Gate.open(record),
      entry: entry,
      tone: Design.tone(entry[:tone] || :mute)
    )
  end

  defp iso(%DateTime{} = at), do: DateTime.to_iso8601(at)
  defp iso(_none), do: nil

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
