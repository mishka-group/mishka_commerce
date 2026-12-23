# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.Now do
  @moduledoc """
  Reads the order again and locks it before an action writes it, so what the action decides is about the order as it is, and
  two at once come one after the other. Every action that moves an order takes it before anything else; the state machine then
  judges the state it finds.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset

  @impl true
  def change(%{action: %{name: action}} = changeset, _opts, _context),
    do: Changeset.before_action(changeset, &(&1 |> locked() |> moved(action)))

  @doc "The changeset about the order as it is now, locked until the transaction ends."
  @spec locked(Changeset.t()) :: Changeset.t()
  def locked(%{data: %{id: id, site_id: site_id}, resource: resource} = changeset) do
    now = Ash.get!(resource, id, tenant: site_id, authorize?: false, lock: :for_update)
    %{changeset | data: now}
  end

  defp moved(%{data: %{state: state}} = changeset, action) do
    case {action, state} do
      {:hold, :open} ->
        AshStateMachine.transition_state(changeset, :on_hold)

      {:hold_for_risk, :open} ->
        AshStateMachine.transition_state(changeset, :on_hold)

      {:release, :on_hold} ->
        AshStateMachine.transition_state(changeset, :open)

      {action, state}
      when action in [:cancel, :go_on_unpaid, :answer_risk, :look_again] and
             state in [:open, :on_hold] ->
        changeset

      _another ->
        Changeset.add_error(changeset, field: :state, message: wrong(state))
    end
  end

  defp wrong(:on_hold), do: dgettext("errors", "This order is on hold already.")
  defp wrong(:open), do: dgettext("errors", "This order is not on hold.")
  defp wrong(:done), do: dgettext("errors", "This order is delivered.")
  defp wrong(:ended), do: dgettext("errors", "This order is cancelled.")
end
