# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Gate do
  @moduledoc """
  What the reader of a table may see and press, asked of gervaz's own rules in one place, so no Commerce
  template shows what gervaz's stock template hides: `restricted` and `visible` on columns, filters and
  their groups, row actions and bulk actions, and the field policies of the resource.

  ## An event sent by hand

  A button that is not drawn can still be sent. `MishkaCommerceWeb.Templates.Gate.Hooks` answers the
  table's events with the same rules, so every Commerce table names it:

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

  It is the second lock: the resource's policies are the first, on every action a page runs.

  ## Two pieces with no button of their own

  The cells of `EditGrid` are opened by a row action named `:edit_cells`, the arrows of `StepCards` by
  one named `:move`. They draw no button; their `restricted` and `visible` say who may, and for which
  record. A resource without the action has no cell to type in and no arrow.
  """

  alias MishkaGervaz.Helpers
  alias MishkaGervaz.Table.Templates.Shared
  alias MishkaGervaz.Table.Web.Events

  @quiet [:edit_cells, :move]

  @doc "The columns the reader sees."
  @spec columns(map(), map()) :: [map()]
  def columns(static, state), do: Helpers.get_visible_columns(static.columns, state)

  @doc "The filters the reader sees: not one that is closed to them, nor one of closed groups alone."
  @spec filters([map()], map(), map()) :: [map()]
  def filters(filters, static, state) do
    {open, closed} =
      Enum.split_with(static.filter_groups || [], &Shared.accessible_group?(&1, state))

    [open, closed] = Enum.map([open, closed], &Enum.flat_map(&1, fn group -> group.filters end))

    Enum.filter(
      filters,
      &(Helpers.accessible?(&1, state) and (&1.name in open or &1.name not in closed))
    )
  end

  @doc "The bulk actions the reader may run in the view they look at."
  @spec bulk_actions(map(), map()) :: [map()]
  def bulk_actions(static, state) do
    Enum.filter(
      static.bulk_actions || [],
      &(Helpers.accessible?(&1, state) and
          Shared.has_visible_bulk_actions?([&1], state.archive_status))
    )
  end

  @doc "The row actions that are buttons, without the two that open a piece."
  @spec buttons(map()) :: [map()]
  def buttons(static),
    do: static.row_actions |> Shared.non_accordion_actions() |> Enum.reject(&(&1.name in @quiet))

  @doc "Whether any row may have a button for the reader."
  @spec buttons?(map(), map()) :: boolean()
  def buttons?(static, state),
    do: Shared.has_user_visible_actions?(buttons(static), static.row_action_dropdowns, state)

  @doc "Whether the reader may run the row action named `name`, on some record or on `record`."
  @spec opens?(map(), map(), atom(), map() | nil) :: boolean()
  def opens?(static, state, name, record \\ nil),
    do: static |> named(name) |> Enum.any?(&allowed?(&1, record, state))

  @doc "Whether the reader may run `action`, on some record (`nil`) or on `record`."
  @spec allowed?(map(), map() | nil, map()) :: boolean()
  def allowed?(action, nil, state), do: Shared.has_user_visible_actions?([action], [], state)

  def allowed?(action, record, state),
    do: allowed?(action, nil, state) and Shared.action_visible?(action, record, state)

  @doc "Every row action of the table, its menus' included, whose name is `name`."
  @spec named(map(), atom()) :: [map()]
  def named(static, name), do: Enum.filter(row_actions(static), &(&1[:name] == name))

  @doc "Every row action of the table, its menus' included."
  @spec row_actions(map()) :: [map()]
  def row_actions(static) do
    items = Enum.flat_map(static.row_action_dropdowns || [], &(&1.items || []))
    Enum.reject((static.row_actions || []) ++ items, &(&1[:type] == :separator))
  end

  @doc """
  The records `ids` as the reader may read them now, in their own store and through the table's own
  read: one of another store, or one that is gone, is not among them.
  """
  @spec records(map(), [term()]) :: [map()]
  def records(state, ids) do
    for id <- ids, record = Events.get_record(state, id, state.archive_status), do: open(record)
  end

  @doc """
  The record a template draws from: `open/1`, and nothing in the field of a column whose `visible`
  function says no to the reader, so a card or a step does not tell what the list keeps from them. A
  column with `visible false` is only a choice of look, and its field stays.
  """
  @spec seen(map(), map()) :: map()
  def seen(record, %{static: %{columns: columns}} = state) do
    for %{name: name, visible: visible} <- columns,
        is_function(visible, 1) and visible.(state) != true,
        reduce: open(record) do
      clean -> Map.replace(clean, name, nil)
    end
  end

  @doc "Whether the field `name` of `record` is one its reader may not read."
  @spec forbidden?(map(), atom()) :: boolean()
  def forbidden?(record, name), do: is_struct(Map.get(record, name), Ash.ForbiddenField)

  @doc """
  The record with nothing in the fields the reader may not read (`Ash.ForbiddenField`), so no template,
  card or function of a page prints one. Records loaded with it are cleaned too.
  """
  @spec open(term()) :: term()
  def open(%Ash.ForbiddenField{}), do: nil
  def open(records) when is_list(records), do: Enum.map(records, &open/1)

  def open(%resource{__meta__: _meta} = record) do
    fields =
      Ash.Resource.Info.fields(resource, [:attributes, :calculations, :aggregates, :relationships])

    Enum.reduce(fields, record, fn %{name: name}, clean ->
      Map.replace(clean, name, clean |> Map.get(name) |> open())
    end)
  end

  def open(value), do: value
end
