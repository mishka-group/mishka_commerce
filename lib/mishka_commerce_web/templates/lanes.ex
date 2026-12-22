# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Lanes do
  @moduledoc """
  The desk of Fulfilment: one tile a lane with how many wait in it, and under them the rows of the
  chosen lane, each with its one next step.

  The lanes are a `:tabs` filter of the resource, named by `template_options lanes: :lane`, so their
  counts are the table's own. `lane_info: {module, function}` gives a lane's look from its value (`""`
  for the lane of everything): `%{icon: _, tone: _, note: _, auto: _}`, `auto` being the words of the
  workflow that works in it. `lanes_title` and `lanes_sub` head the rows. On a phone the lanes are a
  strip that scrolls, and a row's next step is one wide button.
  """

  use MishkaCmsCoreWeb.TableTemplate

  table_template do
    features [:filter, :select, :bulk_actions, :paginate]
  end

  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Templates.{Gate, Parts}
  alias MishkaGervaz.Table.Types.Filter.Tabs
  alias Phoenix.LiveView.JS

  @impl true
  def name, do: :commerce_lanes

  @impl true
  def label, do: gettext("Lanes")

  @impl true
  def icon, do: "hero-view-columns"

  @impl true
  def description, do: gettext("What waits at each step, and the rows of one step")

  @impl true
  def render(assigns) do
    table = Parts.prepare(assigns)
    assigns = assign(assigns, table: table, lanes: lanes(table))

    ~H"""
    <div id={@static.id}>
      <Parts.list table={@table}>
        <:lead>
          <div
            role="group"
            aria-label={gettext("Steps")}
            class="grid gap-2 p-3.5 max-[980px]:flex max-[980px]:overflow-x-auto max-[980px]:px-0 max-[980px]:[scrollbar-width:none]"
            style="grid-template-columns: repeat(auto-fit,minmax(150px,1fr))"
            data-testid={@table.testid <> "-lanes"}
          >
            <button
              :for={lane <- @lanes}
              type="button"
              phx-click={
                JS.push("set_filter", value: %{name: lane.filter, value: lane.value}, target: @myself)
              }
              aria-pressed={to_string(lane.on?)}
              class={[
                "mk-b2 min-w-0 cursor-pointer rounded-[14px] border-[1.5px] px-[13px] py-[11px] text-start max-[980px]:min-w-[132px] max-[980px]:flex-none",
                (lane.on? && "border-[#5b57d6] bg-[#f8f7fe]") || "border-[#ecebe6] bg-white"
              ]}
              data-testid={@table.testid <> "-lane"}
            >
              <span class="flex items-center gap-1.5 text-[11.5px] font-bold text-[#5c5a54]">
                <Components.glyph
                  :if={lane.icon}
                  name={lane.icon}
                  size={13}
                  class={Design.tone(lane.tone).fg}
                />
                <span class="truncate">{lane.label}</span>
                <span :if={lane.auto} class="ms-auto text-[#4f4bcc]" title={lane.auto}>
                  <Components.glyph name="bolt" size={12} />
                  <span class="sr-only">, {lane.auto}</span>
                </span>
              </span>
              <span class={[
                "mt-1 block text-2xl font-semibold text-[#17161a]",
                Components.space_font()
              ]}>
                {lane.count || "–"}
              </span>
              <span
                :if={lane.note}
                class="mt-0.5 block truncate text-[11px] font-medium text-[#6f6d68]"
              >
                {lane.note}
              </span>
            </button>
          </div>
          <Components.card_head
            :if={@table.options[:lanes_title]}
            title={Parts.words(@table.options[:lanes_title])}
            sub={Parts.words(@table.options[:lanes_sub])}
            class="border-t border-[#f0efea] px-5 pt-3.5 pb-3 max-[980px]:px-0"
          />
        </:lead>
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

  defp lanes(%{options: %{lanes: name} = options, static: static, state: state}) do
    case Enum.find(Gate.filters(static.filters, static, state), &(&1.name == name)) do
      nil -> []
      filter -> lanes(filter, name, options, state)
    end
  end

  defp lanes(filter, name, options, state) do
    counts = Map.get(state.filter_counts || %{}, name) || %{}
    chosen = to_string(Map.get(state.filter_values, name) || "")

    for {label, value} <- Tabs.options(filter) do
      Map.merge(
        %{
          filter: name,
          value: value,
          label: Parts.words(label),
          count: counts[value],
          on?: value == chosen,
          icon: nil,
          tone: :mute,
          note: nil,
          auto: nil
        },
        info(options, value)
      )
    end
  end

  defp info(%{lane_info: {module, function}}, value), do: apply(module, function, [value])
  defp info(_options, _value), do: %{}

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
