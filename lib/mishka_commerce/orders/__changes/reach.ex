# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.Reach do
  @moduledoc """
  Moves an order to a step of its store's flow: `how: :next` for a person, `:back` for Undo, `:any` for what the money or another
  part of the shop says, `:follow` for where its parcels are (`MishkaCommerce.Orders.Helpers.Path.plan/4`).

  Before the transaction the order is read, and the plugins are asked: the plugin whose step it is
  (`c:MishkaCommerce.Plugin.FlowStep.ready/2`), then everybody who answers `commerce:order:before_step`. In it the order is
  locked and judged again, so of two who move it at once one does, and the other finds it there and changes nothing. One that
  stands somewhere else by then is refused.

  Packed, Shipped and Delivered are the parcels' (`MishkaCommerce.Delivery.Bring`): who moves an order there packs what is left of it, hands it over, or says
  that the buyer has it, and the order stands there because its parcels do.

  A step back asks nobody: it only takes back what was just done. Nor is anybody asked about the money
  (`MishkaCommerce.Resources.Changes.Ask.told/1`): it is there already.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.Delivery.Bring
  alias MishkaCommerce.Events
  alias MishkaCommerce.Orders.Changes.{Happened, Now}
  alias MishkaCommerce.Orders.{Facts, Flow, Signals}
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Plugin.FlowStep
  alias MishkaCommerce.Resources.Changes.Ask

  @impl true
  def change(changeset, opts, %{actor: actor}) do
    how = opts[:how]

    changeset
    |> asks(how)
    |> Changeset.before_action(&reached(&1, how, actor))
    |> Changeset.after_action(&written/2)
  end

  defp asks(%{context: %{commerce_asked: _question}} = changeset, _how), do: changeset
  defp asks(changeset, how), do: Changeset.before_transaction(changeset, &asked(&1, how))

  defp asked(changeset, how) do
    order = Ash.get!(changeset.resource, changeset.data.id, opts(changeset))

    case {how, Path.plan(how, Flow.steps_with(order), order, to(changeset))} do
      {_how, {:refuse, sentence}} -> refused(changeset, sentence)
      {_how, :there} -> changeset
      {:back, {:ok, _step}} -> changeset
      {_on, {:ok, step}} -> may(changeset, order, step)
    end
  end

  defp may(changeset, order, step) do
    case ask(order, step) do
      :ok -> changeset
      {:error, error} -> Changeset.add_error(changeset, error)
    end
  end

  @doc "Asks the plugin whose step it is, and everybody who answers `commerce:order:before_step`. Before a transaction."
  @spec ask(struct(), map()) :: :ok | {:error, Exception.t()}
  def ask(%{site_id: site_id} = order, %{key: key} = step) do
    facts = Facts.of(order)

    with :ok <- FlowStep.ready(step, facts, site_id),
         {:ok, _context} <-
           Ask.ask(Events.order_before_step(), %{order: facts, step: key}, site_id, :step_key) do
      :ok
    else
      {:refuse, sentence} -> {:error, refusal(sentence)}
      {:error, error} -> {:error, error}
    end
  end

  defp reached(changeset, how, actor) do
    %{data: order} = changeset = Now.locked(changeset)
    steps = Flow.steps_with(order)

    case Path.plan(how, steps, order, to(changeset)) do
      {:ok, step} ->
        brought(
          changeset,
          step,
          steps,
          about(how(how, steps, order, step), changeset, step, actor),
          {how, actor}
        )

      :there ->
        Changeset.set_context(changeset, %{order_step: :there})

      {:refuse, sentence} ->
        refused(changeset, sentence)
    end
  end

  defp how(:follow, steps, %{step_key: at}, step) do
    keys = Enum.map(steps, & &1.key)

    if Enum.find_index(keys, &(&1 == step.key)) < Enum.find_index(keys, &(&1 == at)),
      do: :back,
      else: :any
  end

  defp how(how, _steps, _order, _step), do: how

  defp brought(changeset, step, steps, about, {:follow, _actor}),
    do: stands(changeset, step, steps, about)

  defp brought(%{data: order} = changeset, step, steps, about, {how, actor}) do
    case Bring.parcels(
           order,
           if(how == :back, do: {:back, order.step_key}, else: step.key),
           actor
         ) do
      :ok -> stands(changeset, step, steps, about)
      {:error, error} -> Changeset.add_error(changeset, error)
    end
  end

  defp about(how, %{data: order} = changeset, step, actor) do
    now = DateTime.utc_now()

    actor
    |> Happened.done_by()
    |> Map.merge(%{
      kind: if(how == :back, do: :step_back, else: :step),
      from_step_key: order.step_key,
      step_key: step.key,
      waited_seconds: max(DateTime.diff(now, order.step_since), 0),
      words: Changeset.get_argument(changeset, :words),
      at: now
    })
    |> money(step)
  end

  defp money(%{by: :system} = about, %{key: "paid"}), do: %{about | by: :money}
  defp money(about, _step), do: about

  defp stands(%{data: order} = changeset, step, steps, about) do
    last? = Path.last?(steps, order, step.key)

    changeset
    |> Changeset.set_context(%{order_step: about, order_stage: order.stage})
    |> Changeset.force_change_attributes(%{
      step_id: step.id,
      step_key: step.key,
      step_since: about.at,
      stage: Path.stage(steps, step.key),
      done_at: if(last?, do: about.at)
    })
    |> AshStateMachine.transition_state(if(last?, do: :done, else: :open))
  end

  defp written(%{context: %{order_step: %{kind: kind} = about}} = changeset, order) do
    with {:ok, _event} <-
           Happened.write(order, kind, about |> Map.delete(:kind) |> Map.merge(unpaid(order))),
         :ok <- told(changeset, order, about) do
      reached = Path.reached(order, changeset.context.order_stage)

      {:ok,
       Ash.Resource.set_metadata(order, %{moved: {kind, about.from_step_key}, reached: reached})}
    end
  end

  defp written(_there_already, order), do: {:ok, order}

  defp unpaid(%{step_key: "paid", payment_state: state}) when state in [:on_delivery, :part_paid],
    do: %{facts: %{"payment_state" => to_string(state)}}

  defp unpaid(_order), do: %{}

  defp told(changeset, order, about) do
    signal = %{
      order_id: order.id,
      test: order.test,
      from: about.from_step_key,
      to: order.step_key,
      at: about.at
    }

    Ash.Signals.emit(changeset, Signals, :order_moved, signal, authorize?: false)
  end

  defp to(%{action: %{name: :step_back}} = changeset),
    do: Changeset.get_argument(changeset, :from)

  defp to(changeset), do: Changeset.get_argument(changeset, :to)

  defp opts(%{data: %{site_id: site_id}}), do: [tenant: site_id, authorize?: false]

  defp refused(changeset, sentence), do: Changeset.add_error(changeset, refusal(sentence))

  defp refusal(sentence), do: InvalidChanges.exception(fields: [:step_key], message: sentence)
end
