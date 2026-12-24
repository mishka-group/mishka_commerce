# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Validations.Parts do
  @moduledoc """
  The parts of a rule are ones the store has for its event (`MishkaCommerce.Custom.RuleParts`), each once: none to three conditions
  and one to three steps.

  Who saves it holds the permission of what it looks at and does (`MishkaCommerce.Custom.RuleParts.lacks/5`), since it works as the system.

  Only what is new is looked at while the event stays: a part that was right when it was saved stays, whatever became of its plugin.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Conditions
  alias MishkaCommerce.Custom.{Moments, RuleParts}

  @impl true
  def validate(%{data: data, tenant: site_id} = changeset, _opts, context) do
    event = Changeset.get_attribute(changeset, :event)
    conditions = Changeset.get_attribute(changeset, :conditions) || []
    steps = Changeset.get_attribute(changeset, :steps) || []
    held = if data.event == event and data.id != nil, do: data, else: %{}

    cond do
      event not in Moments.all() ->
        {:error, field: :event, message: dgettext_noop("errors", "is not an event of Commerce")}

      steps == [] ->
        {:error, field: :steps, message: dgettext_noop("errors", "needs one step at least")}

      true ->
        asked = RuleParts.asked(event, site_id)
        done = RuleParts.done(event, site_id)

        with :ok <- right(:conditions, conditions, held, asked),
             :ok <- right(:steps, steps, held, done),
             do: allowed({event, conditions, steps}, site_id, context)
    end
  end

  defp allowed(_rule, _site_id, %{authorize?: false}), do: :ok

  defp allowed({event, conditions, steps}, site_id, %{actor: actor}) do
    case RuleParts.lacks(event, conditions, steps, site_id, actor) do
      nil ->
        :ok

      area ->
        {:error,
         field: :event,
         message: dgettext_noop("errors", "needs a permission you do not have: {$area}"),
         vars: [area: area]}
    end
  end

  defp right(name, given, held, fields) do
    new = given -- (Map.get(held, name) || [])

    cond do
      Enum.uniq(given) != given -> {:error, field: name, message: twice(name)}
      new == [] -> :ok
      Conditions.problem(new, fields) == nil -> :ok
      true -> {:error, field: name, message: wrong(name)}
    end
  end

  defp twice(:conditions), do: dgettext_noop("errors", "has the same condition twice")
  defp twice(:steps), do: dgettext_noop("errors", "has the same step twice")

  defp wrong(:conditions),
    do: dgettext_noop("errors", "has a condition that needs another look")

  defp wrong(:steps), do: dgettext_noop("errors", "has a step that needs another look")
end
