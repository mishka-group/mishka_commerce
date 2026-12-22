# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.GroupedList do
  @moduledoc """
  A short list under headings, for Emails, the built-in rules and the switches of Settings.

  `template_options group: {module, function}` gives, from a record, `%{key: _, label: _, sub: _}` of
  its heading; records of one key stand together, the headings in the order their first record comes.
  A row draws the resource's columns.

  It draws every row read so far at once, so its resource says `keep_loaded_records true`.
  """

  use MishkaCmsCoreWeb.TableTemplate

  table_template do
    features [:filter, :paginate]
  end

  alias MishkaCommerceWeb.Templates.{Gate, Parts}

  @impl true
  def name, do: :commerce_grouped_list

  @impl true
  def label, do: gettext("Groups")

  @impl true
  def icon, do: "hero-queue-list"

  @impl true
  def description, do: gettext("Rows under headings")

  @impl true
  def render(assigns) do
    table = Parts.prepare(assigns)

    assigns =
      assign(assigns,
        table: table,
        groups: groups(Gate.open(assigns.state.loaded_records), table.options)
      )

    ~H"""
    <div id={@static.id}>
      <Parts.list table={@table}>
        <Parts.sheet table={@table}>
          <Parts.head table={@table} />
          <div
            :for={{group, records} <- @groups}
            id={"#{@static.id}-group-#{group.key}"}
            role="rowgroup"
            aria-labelledby={"#{@static.id}-heading-#{group.key}"}
            data-testid={@table.testid <> "-group"}
          >
            <div role="row">
              <div
                role="cell"
                class="border-b border-[#f0efea] bg-[#faf9f7] px-5 pt-[9px] pb-1.5 max-[980px]:border-0 max-[980px]:bg-transparent max-[980px]:px-0"
              >
                <span
                  id={"#{@static.id}-heading-#{group.key}"}
                  class="text-[10.5px] font-bold text-[#6f6d68]"
                >
                  {group.label}
                </span>
                <span :if={group[:sub]} class="ms-2 text-[11px] font-medium text-[#6f6d68]">
                  {group.sub}
                </span>
              </div>
            </div>
            <Parts.row
              :for={record <- records}
              id={"#{@static.id}-row-#{record.id}"}
              table={@table}
              record={record}
            />
          </div>
        </Parts.sheet>
      </Parts.list>
    </div>
    """
  end

  defp groups(records, %{group: {module, function}}) do
    rows = Enum.map(records, &{apply(module, function, [&1]), &1})
    of = Enum.group_by(rows, fn {group, _record} -> group.key end, &elem(&1, 1))

    rows
    |> Enum.map(&elem(&1, 0))
    |> Enum.uniq_by(& &1.key)
    |> Enum.map(&{&1, of[&1.key]})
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
