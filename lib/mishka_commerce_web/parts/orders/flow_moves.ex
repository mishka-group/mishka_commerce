# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.FlowMoves do
  @moduledoc """
  What a press does to a step on the page Order flow, with the words of the toast and what takes it back:

      {:ok, words, undo} = FlowMoves.remove(step, scope)

  The rules are the resource's (`MishkaCommerce.Orders.FlowStep`). This only words them.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Orders.FlowWords
  alias MishkaCommerceWeb.Shared.Refusal

  @typedoc "What takes a press back, for `take_back/2`: the step, and what was true of it."
  @type undo :: {:flow, String.t(), :restore | {:place, non_neg_integer()} | {:facts, map()}}
  @type done :: {:ok, String.t(), undo()} | {:error, String.t()}

  @doc "Puts the step at the place `to` of `steps`, those that are on."
  @spec move(struct(), [struct()], non_neg_integer(), keyword()) :: done()
  def move(%{id: id, label: name} = step, steps, to, scope) do
    from = Enum.find_index(steps, &(&1.id == id))
    before = steps |> List.delete_at(from) |> Enum.at(to - 1)

    step
    |> MishkaCommerce.move_flow_step(to, scope)
    |> said(
      gettext("{$step} comes after {$before} now.", step: name, before: before && before.label),
      {:flow, id, {:place, from}}
    )
  end

  @doc "Whether the buyer sees the step."
  @spec show(struct(), keyword()) :: done()
  def show(%{id: id, label: name, buyer_sees: sees?} = step, scope) do
    words =
      if sees?,
        do: gettext("{$step} is hidden from the buyer.", step: name),
        else: gettext("The buyer sees {$step} now.", step: name)

    step
    |> MishkaCommerce.show_flow_step(not sees?, scope)
    |> said(words, {:flow, id, {:facts, %{buyer_sees: sees?}}})
  end

  @doc "Takes the store's own name off."
  @spec first_name(struct(), keyword()) :: done()
  def first_name(%{id: id, label: name, first_label: first} = step, scope) do
    step
    |> MishkaCommerce.use_first_step_name(scope)
    |> said(
      gettext("{$step} is called {$first} again.", step: name, first: first),
      {:flow, id, {:facts, Map.take(step, [:name, :who, :target_hours])}}
    )
  end

  @doc "Deletes a step of the store's own."
  @spec remove(struct(), keyword()) :: done()
  def remove(%{id: id, label: name} = step, scope) do
    step
    |> MishkaCommerce.remove_flow_step(scope)
    |> said(gettext("{$step} is deleted.", step: name), {:flow, id, :restore})
  end

  defp said({:ok, _step}, words, undo), do: {:ok, words, undo}
  defp said({:error, error}, _words, _undo), do: {:error, Refusal.sentence(error)}

  @doc "What is asked before a step is deleted."
  @spec ask_remove(struct(), struct(), struct(), non_neg_integer()) :: keyword()
  def ask_remove(%{label: name}, before, next, waiting) do
    [
      title: gettext("Delete the step {$step}?", step: name),
      body:
        gettext("Orders then go from {$before} straight to {$next}. {$waiting}",
          before: before.label,
          next: next.label,
          waiting: waiting_said(waiting)
        ),
      confirm_label: gettext("Delete the step"),
      tone: :danger
    ]
  end

  defp waiting_said(0), do: gettext("No order waits at it now.")

  defp waiting_said(count) do
    gettext("{$orders} at this step go on from there; none is lost.",
      orders: FlowWords.orders(count)
    )
  end

  @doc "Takes a press back."
  @spec take_back(undo(), keyword()) :: :ok | {:error, String.t()}
  def take_back({:flow, id, what}, scope) do
    with {:ok, step} <- MishkaCommerce.flow_step(id, scope),
         {:ok, _step} <- back(what, step, scope) do
      :ok
    else
      {:error, error} -> {:error, Refusal.sentence(error)}
    end
  end

  defp back(:restore, step, scope), do: MishkaCommerce.restore_flow_step(step, scope)
  defp back({:place, to}, step, scope), do: MishkaCommerce.move_flow_step(step, to, scope)

  defp back({:facts, %{buyer_sees: sees?}}, step, scope),
    do: MishkaCommerce.show_flow_step(step, sees?, scope)

  defp back({:facts, facts}, step, scope),
    do: MishkaCommerce.update_flow_step(step, facts, scope)
end
