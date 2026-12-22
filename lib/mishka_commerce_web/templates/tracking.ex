# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Tracking do
  @moduledoc """
  Where one parcel is, for One shipment and One return, each a table of that one record.
  `template_options entry: {module, function}` makes, from the record:

      %{caption: "Arrives", value: "Tomorrow, by 18:00", note: "2 days on its way", side: "…",
        share: 60, stops: [%{label: "Picked up", note: "Lisbon", at: "Mon 09:12", state: :done}]}

  A stop's `state` is `:done`, `:now`, `:later` or `:bad`. `share` is how far along the way it is, from 0 to
  100; without it, it is read from the stops. The scans under it are a table of their own
  (`MishkaCommerceWeb.Templates.Stream`). On a phone the way stands upright.
  """

  use MishkaCmsCoreWeb.TableTemplate

  table_template do
    features []
  end

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Parts

  @impl true
  def name, do: :commerce_tracking

  @impl true
  def label, do: gettext("On its way")

  @impl true
  def icon, do: "hero-truck"

  @impl true
  def description, do: gettext("Where one parcel is")

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :table, Parts.prepare(assigns))

    ~H"""
    <div id={@static.id}>
      <Parts.list table={@table} surface={false} filters={false}>
        <div id={"#{@static.id}-rows"} phx-update="stream">
          <.way :for={{id, record} <- @stream} id={id} table={@table} record={record} />
        </div>
      </Parts.list>
    </div>
    """
  end

  attr(:id, :string, required: true)
  attr(:table, :map, required: true)
  attr(:record, :any, required: true)

  defp way(%{table: %{options: options, state: state}, record: record} = assigns) do
    entry = Parts.entry(options, record, state)
    assigns = assign(assigns, entry: entry, share: entry[:share] || share(entry.stops))

    ~H"""
    <section
      id={@id}
      class={[
        "rounded-2xl px-[26px] pt-[22px] pb-5 text-white max-[640px]:px-5",
        Components.dark_block()
      ]}
      data-testid={@table.testid <> "-way"}
    >
      <div class="flex flex-wrap items-end justify-between gap-3">
        <div>
          <div class="text-[11px] font-bold text-[#b9b7c0]">{@entry.caption}</div>
          <div class={["mt-1 text-[30px] leading-tight font-semibold", Components.space_font()]}>
            {@entry.value}
          </div>
          <div :if={@entry[:note]} class="mt-1 text-xs font-medium text-[#b9b7c0]">{@entry.note}</div>
        </div>
        <div :if={@entry[:side]} class="text-xs font-medium text-[#b9b7c0]">{@entry.side}</div>
      </div>
      <div class="relative mt-7 max-[640px]:hidden" aria-hidden="true">
        <div class="absolute inset-x-0 top-1.5 border-t-4 border-dashed border-[#3a3942]"></div>
        <div
          class="absolute start-0 top-1.5 h-1 rounded bg-[linear-gradient(90deg,#6d69e6,#a9a6f5)] transition-[width] duration-500"
          style={"width: #{@share}%"}
        >
        </div>
      </div>
      <ol class="relative m-0 flex list-none justify-between gap-2 p-0 max-[640px]:mt-5 max-[640px]:flex-col max-[640px]:gap-4">
        <li
          :for={{stop, index} <- Enum.with_index(@entry.stops)}
          aria-current={stop.state == :now && "step"}
          class={[
            "flex min-w-0 flex-1 flex-col gap-1 max-[640px]:flex-row max-[640px]:flex-wrap max-[640px]:items-center max-[640px]:gap-x-3",
            align(index, length(@entry.stops))
          ]}
          data-testid={@table.testid <> "-stop"}
        >
          <span class={[
            "flex size-4 flex-none items-center justify-center rounded-full border-[3px]",
            mark(stop.state)
          ]}></span>
          <span class={[
            "mt-1.5 text-xs font-bold max-[640px]:mt-0",
            stop.state == :later && "text-[#b9b7c0]"
          ]}>
            {stop.label}
            <span class="sr-only">{state_words(stop.state)}</span>
          </span>
          <span :if={stop[:note]} class="text-[11px] font-medium text-[#b9b7c0]">{stop.note}</span>
          <span :if={stop[:at]} class={["text-[10.5px] text-[#b9b7c0]", Components.mono_font()]}>
            {stop.at}
          </span>
        </li>
      </ol>
    </section>
    """
  end

  defp share([_first | [_second | _more] = ways] = stops) do
    behind = Enum.count(stops, &(&1.state in [:done, :now, :bad]))
    round(max(behind - 1, 0) / length(ways) * 100)
  end

  defp share(_too_few), do: 0

  defp align(0, _count), do: "items-start"

  defp align(index, count) when index == count - 1,
    do: "items-end text-end max-[640px]:text-start"

  defp align(_index, _count), do: "items-center text-center max-[640px]:text-start"

  defp mark(:done), do: "border-[#6d69e6] bg-[#6d69e6]"
  defp mark(:now), do: "border-white bg-[#6d69e6] mk-pulse"
  defp mark(:bad), do: "border-[#ffd9e1] bg-[#c8546d]"
  defp mark(:later), do: "border-[#3a3942] bg-[#17161a]"

  defp state_words(:done), do: gettext("done")
  defp state_words(:now), do: gettext("now")
  defp state_words(:bad), do: gettext("has a problem")
  defp state_words(:later), do: gettext("not yet")

  @impl true
  def render_item(assigns) do
    assigns = assign(assigns, :table, Parts.prepare(assigns))

    ~H"""
    <.way id={@id} table={@table} record={@record} />
    """
  end

  @impl true
  def render_loading(assigns), do: Parts.loading(assigns)
end
