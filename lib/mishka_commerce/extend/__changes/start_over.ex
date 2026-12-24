# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Changes.StartOver do
  @moduledoc """
  Puts a `MishkaCommerce.Extend.WebhookDelivery` in the queue again, with its five tries, or a new test of a webhook with
  `test: true`. A webhook that is off or removed is refused, and so is a call that arrived or is still on its way.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Extend.Webhook

  @off dgettext_noop("errors", "This webhook is off. Turn it on first.")
  @gone dgettext_noop("errors", "This webhook was removed.")
  @waits dgettext_noop("errors", "It is on its way already.")
  @arrived dgettext_noop("errors", "It arrived already.")
  @fresh %{state: :waiting, failure: nil, status_code: nil, took_ms: nil, tries: 0}

  @impl true
  def change(changeset, opts, _context),
    do: Changeset.before_action(changeset, &started(&1, opts[:test] == true))

  defp started(%{data: %{state: :waiting}} = changeset, false),
    do: Changeset.add_error(changeset, field: :state, message: @waits)

  defp started(%{data: %{state: :sent}} = changeset, false),
    do: Changeset.add_error(changeset, field: :state, message: @arrived)

  defp started(changeset, test?) do
    id =
      if test?,
        do: Changeset.get_argument(changeset, :webhook_id),
        else: changeset.data.webhook_id

    case Ash.get(Webhook, id, tenant: changeset.tenant, authorize?: false, error?: false) do
      {:ok, %{on: true, events: [first | _more]}} ->
        changeset
        |> Changeset.force_change_attributes(@fresh)
        |> Changeset.force_change_attribute(:next_try_at, DateTime.utc_now())
        |> about(test?, id, first)

      {:ok, %{on: false}} ->
        Changeset.add_error(changeset, field: :webhook_id, message: @off)

      _gone ->
        Changeset.add_error(changeset, field: :webhook_id, message: @gone)
    end
  end

  defp about(changeset, false, _id, _event), do: changeset

  defp about(changeset, true, id, event),
    do: Changeset.force_change_attributes(changeset, %{webhook_id: id, event: event, test: true})
end
