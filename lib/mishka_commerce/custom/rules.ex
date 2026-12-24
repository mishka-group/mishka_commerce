# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Rules do
  @moduledoc """
  The rules of a store at work (`MishkaCommerce.Custom.Rule`): hears what happened by the door of whoever must hear it for sure
  (`MishkaCommerce.Extend.Happening`), opens a run (`MishkaCommerce.Custom.RuleRun`) for each rule that waits for it, and tries a rule out
  without doing anything.

      Rules.try_out(%{event: "order.paid", conditions: [...]}, site_id)
      #=> %{looked: 200, fits: 12, some: [%Order{}, ...], half: 31, double: 3}

  What a rule did has `by_rule`, and no rule hears it: a rule can never call itself, straight or around
  another.
  """

  @behaviour MishkaCommerce.Extend.Happening

  require Ash.Query

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Custom.{Moments, Rule, RuleParts, RuleRun, Steps}
  alias MishkaCommerce.Extend.Happening

  @looked 200
  @shown 6

  @typedoc """
  What a rule would have done: of the last `looked` records its event happened to, how many it `fits`, `some` of them, and with an
  amount in it how many with `half` and `double` of it.
  """
  @type tried :: %{
          looked: non_neg_integer(),
          fits: non_neg_integer(),
          some: [struct()],
          half: non_neg_integer() | nil,
          double: non_neg_integer() | nil
        }

  @impl true
  def waits?(event, site_id),
    do: event in Moments.all() and MishkaCommerce.rules_listening!(event, scope(site_id)) != []

  @impl true
  def happened(%Happening{by_rule: "" <> _run_id}), do: :ok

  def happened(%Happening{event: event, site_id: site_id} = happening) do
    if event in Moments.all() do
      for rule <- MishkaCommerce.rules_listening!(event, scope(site_id)),
          do: open(rule, Moments.of(happening), site_id)
    end

    :ok
  end

  defp open(%{id: rule_id, conditions: conditions, steps: steps}, heard, site_id) do
    about = Map.merge(heard, %{rule_id: rule_id, conditions: conditions, steps: steps})

    RuleRun
    |> Changeset.for_create(:system_open, about, scope(site_id))
    |> Ash.create!(return_skipped_upsert?: true)
  end

  defp scope(site_id), do: [tenant: site_id, authorize?: false]

  @doc """
  What a rule with these parts would have run for, of the last records its event happened to. It does nothing. The `actor` of
  `opts` must be allowed to read what it looks at, or the answer is a sentence.
  """
  @spec try_out(Rule.t() | map(), keyword()) :: {:ok, tried()} | {:error, String.t()}
  def try_out(%{event: event, conditions: conditions}, opts) do
    site_id = Keyword.fetch!(opts, :tenant)

    case RuleParts.lacks(event, conditions, [], site_id, opts[:actor]) do
      nil -> {:ok, tried(event, conditions, site_id)}
      area -> {:error, gettext("This needs a permission you do not have: {$area}.", area: area)}
    end
  end

  defp tried(event, conditions, site_id) do
    looked = looked(event, site_id)
    fits = fitting(looked, event, conditions, site_id)

    %{
      looked: length(looked),
      fits: length(fits),
      some: some(fits, event, site_id),
      half: other(looked, event, conditions, site_id, "0.5"),
      double: other(looked, event, conditions, site_id, "2")
    }
  end

  @doc "How many times a rule heard its event and did nothing, since its conditions were not so. A run like that is kept for a week."
  @spec no_match(Rule.t()) :: non_neg_integer()
  def no_match(%Rule{id: id, site_id: site_id}) do
    RuleRun
    |> Ash.Query.filter(rule_id == ^id and state == :skipped and why == :no_match)
    |> Ash.count!(tenant: site_id, authorize?: false)
  end

  defp looked(event, site_id) do
    event
    |> RuleParts.fits([], site_id)
    |> without_tests(Moments.subject(event))
    |> Moments.happened_to(event)
    |> Ash.Query.unset(:sort)
    |> Ash.Query.sort(newest(Moments.subject(event)))
    |> Ash.Query.select([:id])
    |> Ash.Query.limit(@looked)
    |> Ash.read!()
    |> Enum.map(& &1.id)
  end

  defp without_tests(query, :order), do: Ash.Query.filter(query, not test)
  defp without_tests(query, :product), do: query

  defp newest(:order), do: [placed_at: :desc]
  defp newest(:product), do: [updated_at: :desc]

  defp fitting([], _event, _conditions, _site_id), do: []

  defp fitting(looked, event, conditions, site_id) do
    found =
      event
      |> RuleParts.fits(conditions, site_id)
      |> Ash.Query.filter(id in ^looked)
      |> Ash.Query.select([:id])
      |> Ash.read!()
      |> MapSet.new(& &1.id)

    Enum.filter(looked, &(&1 in found))
  end

  defp some(fits, event, site_id) do
    shown = Enum.take(fits, @shown)

    event
    |> RuleParts.fits([], site_id)
    |> Ash.Query.filter(id in ^shown)
    |> Ash.read!()
    |> Enum.sort_by(&Enum.find_index(shown, fn id -> id == &1.id end))
    |> Enum.map(fn %{id: id} = record ->
      about = %{subject: Moments.subject(event), record_id: id, variant_id: nil, site_id: site_id}
      %{id: id, called: Steps.called(record, about), link: Steps.link(about)}
    end)
  end

  defp other(looked, event, conditions, site_id, times) do
    changed = Enum.map(conditions, &multiplied(&1, times))

    if changed != conditions,
      do: looked |> fitting(event, changed, site_id) |> length()
  end

  defp multiplied(%{"value" => %{"amount" => _amount} = kept} = condition, times) do
    amount = kept |> Amount.held() |> Money.mult!(Decimal.new(times)) |> Amount.round()
    %{condition | "value" => Amount.kept(amount)}
  end

  defp multiplied(condition, _times), do: condition
end
