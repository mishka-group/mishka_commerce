# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Gate.Hooks do
  @moduledoc """
  Refuses a table event the reader has no button for (`MishkaCommerceWeb.Templates.Gate`), before
  gervaz runs it or hands it to the page: a row action that is hidden from them, is of a record they
  cannot read or that the table does not have, and a bulk action hidden from them. A resource's own
  hooks run after it, as they do without it.
  """

  use MishkaGervaz.Table.Web.Events.HookRunner

  alias MishkaCommerceWeb.Templates.Gate
  alias MishkaGervaz.Table.Web.Events

  # Gervaz finds these by their type, and asks `:before_row_action` for them.
  @by_type ["delete", "destroy", "unarchive", "permanent_destroy"]

  @impl true
  def run_hook(hooks, {:on_event, event} = hook, [payload, state] = args) do
    case event in @by_type or row_event?(event, payload, state) do
      true -> super(hooks, hook, args)
      false -> {:error, :refused}
    end
  end

  def run_hook(hooks, {:on_bulk_action, name} = hook, [_ids, state] = args),
    do: bulk(name, state, fn -> super(hooks, hook, args) end)

  def run_hook(hooks, {:before_bulk_action, name} = hook, [_ids, state] = args),
    do: bulk(name, state, fn -> super(hooks, hook, args) end)

  def run_hook(hooks, {:before_row_action, name} = hook, [record, state | _more] = args) do
    case typed?(name, record, state) do
      true -> super(hooks, hook, args)
      false -> {:halt, :refused}
    end
  end

  def run_hook(hooks, :on_expand, [id, %{assigns: %{table_state: state}} = socket] = args) do
    state.static
    |> Gate.row_actions()
    |> Enum.filter(&(&1[:type] == :accordion))
    |> open?(id, state)
    |> case do
      true -> super(hooks, :on_expand, args)
      false -> {:halt, socket}
    end
  end

  def run_hook(hooks, hook, args), do: super(hooks, hook, args)

  defp bulk(name, state, run) do
    case Enum.any?(
           Gate.bulk_actions(state.static, state),
           &(to_string(&1.name) == to_string(name))
         ) do
      true -> run.()
      false -> {:halt, :refused}
    end
  end

  defp row_event?(event, payload, state) do
    state.static
    |> Gate.row_actions()
    |> Enum.filter(&(to_string(&1[:event] || &1.name) == event))
    |> open?(payload["id"], state)
  end

  defp open?([], _id, _state), do: false
  defp open?(_actions, nil, _state), do: false

  defp open?(actions, id, state) do
    case Events.get_record(state, id, state.archive_status) do
      nil -> false
      record -> Enum.any?(actions, &Gate.allowed?(&1, record, state))
    end
  end

  defp typed?(_name, nil, _state), do: false

  defp typed?(name, record, state) do
    type = if name == :delete, do: :destroy, else: name

    state.static
    |> Gate.row_actions()
    |> Enum.any?(&(name_or_type?(&1, name, type) and Gate.allowed?(&1, record, state)))
  end

  defp name_or_type?(action, name, type),
    do: action[:type] == type or action[:name] == name or action[:action] == name
end
