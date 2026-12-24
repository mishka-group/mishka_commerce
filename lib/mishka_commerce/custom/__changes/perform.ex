# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Changes.Perform do
  @moduledoc """
  Does a run of a rule (`MishkaCommerce.Custom.RuleRun`): asks the database whether the conditions hold for the record, then does the
  steps one after the other and writes down each one, so another try goes on where this one stopped. That one does not ask
  the conditions again, since the first steps may have changed what they look at. It runs outside a transaction,
  since a step may ask a plugin.

  The first step that cannot be done ends the run as `:failed`, and the people who keep the rules are told which rule and which record, once an hour for
  each rule. So does `broken: true`, what the job calls when this server failed three times.

  A rule that runs for one record more than ten times in an hour is stopped with a sentence. What a rule does starts no other rule, so
  that is another system that answers it, back and forth.

  Telemetry: `[:mishka_cms, :commerce_custom, :rule_ran]`, `%{steps:, waited_ms:}` and `%{site_id:, rule_id:, event:, state:}`.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCmsCore.Notify
  alias MishkaCommerce.Custom.{Rule, RuleParts, RuleRun, Steps}
  alias MishkaCommerce.Failure

  @ran [:mishka_cms, :commerce_custom, :rule_ran]
  @page "/admin/dashboard/commerce/rules"
  @permission "admin:dashboard:commerce:settings"
  @most_in_an_hour 10

  @impl true
  def change(changeset, opts, _context) do
    Changeset.before_action(changeset, fn %{data: run} = changeset ->
      ended = Map.put(ended(run, opts[:broken] || false), :ended_at, DateTime.utc_now())
      Changeset.force_change_attributes(changeset, ended)
    end)
    |> Changeset.after_action(fn _changeset, run ->
      count(run)
      if run.state == :failed, do: tell(run)
      {:ok, run}
    end)
  end

  defp ended(_run, true),
    do: %{state: :failed, error: gettext("The server stopped in the middle of it.")}

  defp ended(%{site_id: site_id} = run, false) do
    rule = Ash.get!(Rule, run.rule_id, action: :every, tenant: site_id, authorize?: false)

    cond do
      not rule.on or rule.archived_at != nil -> %{state: :skipped, why: :switched_off}
      run.outcomes == [] and too_often?(run) -> %{state: :failed, error: too_often()}
      true -> run |> record() |> looked_at(run, rule)
    end
  end

  defp record(%{outcomes: []} = run), do: {found(run, []), found(run, run.conditions)}
  defp record(run), do: {found(run, []), found(run, [])}

  defp found(%{record_id: id, site_id: site_id} = run, conditions) do
    run.event
    |> RuleParts.fits(conditions, site_id)
    |> Ash.Query.filter(id == ^id)
    |> Ash.read_one!()
  end

  defp looked_at({nil, _fits}, _run, _rule), do: %{state: :skipped, why: :gone}
  defp looked_at({_there, nil}, _run, _rule), do: %{state: :skipped, why: :no_match}

  defp looked_at({_there, record}, run, rule) do
    run = note(run, %{called: Steps.called(record, run)})
    run.steps |> Enum.drop(length(run.outcomes)) |> does(run, rule.name)
  end

  defp does([], run, _rule), do: run |> told() |> Map.merge(%{state: :done, error: nil})

  defp does([step | rest], run, rule) do
    case Steps.run(step, run, found(run, []), rule) do
      {:ok, outcome} -> does(rest, note(run, %{outcomes: run.outcomes ++ [outcome]}), rule)
      {:error, sentence} -> run |> told() |> Map.merge(%{state: :failed, error: sentence})
    end
  end

  defp told(run), do: Map.take(run, [:called, :outcomes])

  defp note(run, fields),
    do: Ash.update!(run, fields, action: :system_note, tenant: run.site_id, authorize?: false)

  defp too_often?(%{rule_id: rule_id, record_id: record_id, id: id, site_id: site_id}) do
    RuleRun
    |> Ash.Query.filter(
      rule_id == ^rule_id and record_id == ^record_id and id != ^id and state == :done and
        inserted_at > ago(1, :hour)
    )
    |> Ash.count!(tenant: site_id, authorize?: false) >= @most_in_an_hour
  end

  defp too_often do
    gettext(
      """
      .input {$most :number}
      .match $most
      one {{It ran {$most} time for this record in an hour, so it was stopped. Something else answers what it does.}}
      *   {{It ran {$most} times for this record in an hour, so it was stopped. Something else answers what it does.}}\
      """,
      most: @most_in_an_hour
    )
  end

  defp count(run) do
    :telemetry.execute(
      @ran,
      %{
        steps: length(run.outcomes),
        waited_ms: DateTime.diff(run.ended_at, run.inserted_at, :millisecond)
      },
      %{site_id: run.site_id, rule_id: run.rule_id, event: run.event, state: run.state}
    )
  end

  defp tell(%{rule_id: rule_id, id: id, site_id: site_id} = run) do
    told_already? =
      RuleRun
      |> Ash.Query.filter(
        rule_id == ^rule_id and id != ^id and state == :failed and ended_at > ago(1, :hour)
      )
      |> Ash.exists?(tenant: site_id, authorize?: false)

    if not told_already?, do: notify(run)
  end

  defp body(%{rule_id: rule_id, site_id: site_id, error: error} = run) do
    %{name: rule} = Ash.get!(Rule, rule_id, action: :every, tenant: site_id, authorize?: false)

    case run.called || called(run) do
      nil ->
        gettext("\"{$rule}\": {$why}", rule: rule, why: error)

      record ->
        gettext("\"{$rule}\", for {$record}: {$why}", rule: rule, record: record, why: error)
    end
  end

  defp called(run) do
    with %{} = record <- found(run, []), do: Steps.called(record, run)
  end

  defp notify(run) do
    told =
      Notify.deliver(
        %{
          type: "commerce:rule:failed",
          title: gettext_noop("A rule could not finish"),
          body: body(run),
          severity: :warn,
          link: "#{@page}?rule=#{run.rule_id}",
          source: "mishka_commerce"
        },
        site_id: run.site_id,
        tenant_permissions: @permission,
        master_permissions: @permission
      )

    with {:error, error} <- told,
         do: Failure.log("telling that a rule failed", :error, error, [])
  end
end
