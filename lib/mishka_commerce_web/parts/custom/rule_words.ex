# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Custom.RuleWords do
  @moduledoc """
  What the page Rules says about a rule (`MishkaCommerce.Custom.Rule`): its parts in words, how it ran, what trying it out found, and
  what its form offers.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Conditions
  alias MishkaCommerce.Custom.{Moments, RuleParts, Rules}
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerceWeb.UIAdapter

  @subjects %{order: "order.paid", product: "stock.low"}

  @doc "What can be asked and done in the store about an order and a product, read once for all the rules of the page."
  @spec parts(String.t()) :: %{atom() => %{asked: [map()], done: [map()]}}
  def parts(site_id) do
    Map.new(@subjects, fn {subject, event} ->
      {subject, %{asked: RuleParts.asked(event, site_id), done: RuleParts.done(event, site_id)}}
    end)
  end

  @doc "The rule in words: `%{when: _, ifs: [_], thens: [_]}`."
  @spec said(map(), map()) :: %{when: String.t(), ifs: [String.t()], thens: [String.t()]}
  def said(%{event: event, conditions: conditions, steps: steps}, parts) do
    %{asked: asked, done: done} = parts[Moments.subject(event)]

    %{
      when: Moments.label(event),
      ifs: Enum.map(conditions, &Conditions.words(&1, asked)),
      thens: Enum.map(steps, &RuleParts.step_words(&1, done))
    }
  end

  @doc "How it ran, in one line."
  @spec ran(map()) :: String.t()
  def ran(%{ran: 0, last_ran_at: nil, failed: failed}) when failed > 0,
    do: gettext("It has not worked yet.")

  def ran(%{ran: 0, last_ran_at: nil}), do: gettext("It has not run yet.")
  def ran(%{ran: 0}), do: gettext("It did not run in the last 30 days.")

  def ran(%{ran: count, last_ran_at: at}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{Ran once in 30 days, {$ago}.}}
      *   {{Ran {$count} times in 30 days, last {$ago}.}}\
      """,
      count: count,
      ago: Localized.ago(at)
    )
  end

  @doc "\"3 conditions\"."
  @spec conditions(non_neg_integer()) :: String.t()
  def conditions(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} condition}}\n* {{{$count} conditions}}",
      count: count
    )
  end

  @doc "\"2 steps\"."
  @spec steps(non_neg_integer()) :: String.t()
  def steps(count) do
    gettext(".input {$count :number}\n.match $count\none {{{$count} step}}\n* {{{$count} steps}}",
      count: count
    )
  end

  @doc "\"2 runs failed\"."
  @spec failed(pos_integer()) :: String.t()
  def failed(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} run failed}}\n* {{{$count} runs failed}}",
      count: count
    )
  end

  @doc "How often it looked at a record it did not fit."
  @spec unfit(pos_integer()) :: String.t()
  def unfit(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{Once in the last 7 days it happened and a condition did not hold, so nothing was done.}}
      *   {{{$count} times in the last 7 days it happened and a condition did not hold, so nothing was done.}}\
      """,
      count: count
    )
  end

  @doc "What trying it out found (`MishkaCommerce.Custom.Rules.try_out/2`)."
  @spec tried(map(), String.t()) :: String.t()
  def tried(%{looked: 0}, event) do
    if Moments.subject(event) == :order,
      do: gettext("No order of the store got this far yet, so there is nothing to try it on."),
      else: gettext("No product of the store got this far yet, so there is nothing to try it on.")
  end

  def tried(%{fits: fits, looked: looked} = tried, event) do
    said =
      if Moments.subject(event) == :order,
        do:
          gettext(
            """
            .input {$fits :number}
            .input {$all :number}
            .match $all
            one {{It would have run on {$fits} of the {$all} order this happened to.}}
            *   {{It would have run on {$fits} of the last {$all} orders this happened to.}}\
            """,
            fits: fits,
            all: looked
          ),
        else:
          gettext(
            """
            .input {$fits :number}
            .input {$all :number}
            .match $all
            one {{It would have run on {$fits} of the {$all} product this happened to.}}
            *   {{It would have run on {$fits} of the last {$all} products this happened to.}}\
            """,
            fits: fits,
            all: looked
          )

    [said, other(tried)] |> Enum.reject(&is_nil/1) |> Enum.join(" ")
  end

  defp other(%{half: nil}), do: nil

  defp other(%{half: half, double: double}) do
    gettext("With half the amount on {$half}, with double the amount on {$double}.",
      half: half,
      double: double
    )
  end

  ## The form

  @doc "The events a rule can wait for."
  @spec events(map()) :: [{String.t(), String.t()}]
  def events(_state), do: Enum.map(Moments.all(), &{Moments.label(&1), &1})

  @doc "What the \"if\" of the form can ask, by the event that is chosen."
  @spec asked(map()) :: [map()]
  def asked(state), do: state |> event() |> RuleParts.asked(FormStore.store(state))

  @doc "What the \"then\" of the form can do, by the event that is chosen."
  @spec done(map()) :: [map()]
  def done(state), do: state |> event() |> RuleParts.done(FormStore.store(state))

  defp event(state) do
    case FormStore.value(state, :event) || held(state) do
      "" <> event when event != "" -> event
      _none_yet -> "order.paid"
    end
  end

  defp held(%{form: %{data: %{event: event}}}), do: event
  defp held(%{defaults: %{event: event}}), do: event
  defp held(_state), do: nil

  @doc "What the rule of the form would have done, counted while it is filled in."
  @spec fits(map(), map()) :: Phoenix.LiveView.Rendered.t()
  def fits(assigns, state) do
    assigns = assign(assigns, found: found(state))

    ~H"""
    <div :if={@found} class="mb-4" data-testid="commerce-rule-fits">
      <UIAdapter.alert type={elem(@found, 0)} content={elem(@found, 1)} />
    </div>
    """
  end

  defp found(state) do
    event = event(state)

    with site_id when is_binary(site_id) <- FormStore.store(state),
         conditions when is_list(conditions) <- FormStore.value(state, :conditions) || [],
         nil <- problem(conditions, event, site_id) do
      case Rules.try_out(%{event: event, conditions: conditions},
             tenant: site_id,
             actor: state.current_user
           ) do
        {:ok, tried} -> {:info, tried(tried, event)}
        {:error, sentence} -> {:warning, sentence}
      end
    else
      _not_filled_in -> nil
    end
  end

  defp problem([], _event, _site_id), do: nil

  defp problem(conditions, event, site_id),
    do: Conditions.problem(conditions, RuleParts.asked(event, site_id))
end
