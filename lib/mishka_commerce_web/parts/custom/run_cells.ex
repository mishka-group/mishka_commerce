# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Custom.RunCells do
  @moduledoc """
  The cells of the runs of one rule (`MishkaCommerce.Custom.RuleRun`): which record it was, for who may read it, and how it went.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Custom.{Moments, RuleParts, Steps}
  alias MishkaCommerceWeb.{Components, Design}

  @doc "The runs of the rule `id`, without those a condition did not hold for."
  @spec of_rule(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def of_rule(query, id, _state) when is_binary(id),
    do: Ash.Query.filter(query, rule_id == ^id and state != :skipped)

  def of_rule(query, _none, _state), do: Ash.Query.filter(query, false)

  @doc "Whether a person can have it tried again."
  @spec failed?(map(), map()) :: boolean()
  def failed?(run, _state), do: run.state == :failed

  @doc "The record, with the way to it, and when."
  @spec record(map()) :: Phoenix.LiveView.Rendered.t()
  def record(run) do
    assigns = %{
      __changed__: nil,
      called: called(run),
      link: if(is_binary(run.record_id), do: Steps.link(run)),
      event: Moments.label(run.event),
      ago: Localized.ago(run.inserted_at)
    }

    ~H"""
    <span class="block min-w-0">
      <.link
        :if={@link}
        navigate={@link}
        class="block text-[12.5px] font-bold [overflow-wrap:anywhere] text-[#4f4bcc] no-underline"
      >
        <bdi>{@called}</bdi>
      </.link>
      <span :if={!@link} class="block text-[12.5px] font-bold text-[#3a382f]">{@called}</span>
      <span class="block text-[11px] font-medium text-[#6f6d68]">{@event} · {@ago}</span>
    </span>
    """
  end

  defp called(%{called: "" <> called}), do: called
  defp called(%{subject: :order}), do: gettext("An order")
  defp called(_run), do: gettext("A product")

  @doc "How it went: each step that is done, and the sentence of the one that was not."
  @spec result(map()) :: Phoenix.LiveView.Rendered.t()
  def result(run) do
    assigns = %{__changed__: nil, pill: pill(run.state), said: said(run)}

    ~H"""
    <span class="flex min-w-0 flex-col items-start gap-1">
      <Components.pill entry={@pill} />
      <span :if={@said} class="text-[11px] font-medium [overflow-wrap:anywhere] text-[#6f6d68]">{@said}</span>
    </span>
    """
  end

  defp pill(:done), do: Design.pill(:ok, gettext("Done"))
  defp pill(:failed), do: Design.pill(:bad, gettext("Failed"))
  defp pill(_waiting), do: Design.pill(:info, gettext("Runs now"))

  defp said(%{state: :failed, error: "" <> error}), do: error
  defp said(%{state: :failed}), do: gettext("A step could not be done.")

  defp said(%{state: :done, steps: steps, outcomes: outcomes} = run) do
    known = RuleParts.done(run.event, run.site_id)

    steps
    |> Enum.zip(outcomes)
    |> Enum.map_join(" · ", fn
      {step, :done} -> RuleParts.step_words(step, known)
      {step, :nothing} -> gettext("{$step}: not needed", step: RuleParts.step_words(step, known))
    end)
  end

  defp said(_waiting), do: nil
end
