# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Changes.Send do
  @moduledoc """
  One try of a `MishkaCommerce.Extend.WebhookDelivery` (`MishkaCommerce.Extend.Sending.try/2`), and what follows from it: it
  arrived, it is tried again later, or it is given up. The webhook counts the ones it lost in a row by it
  (`MishkaCommerce.Extend.Changes.Reckon`), a test aside. The call is made before the transaction, so no connection to the database
  waits for a slow address.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Extend.{Sending, Webhook}

  # The seconds before the second, the third, the fourth and the fifth try: five within a day.
  @waits [60, 900, 7_200, 43_200]
  @tries length(@waits) + 1
  # What no later try changes.
  @final [:off, :unreadable]

  @doc "How often a call is tried."
  @spec tries() :: pos_integer()
  def tries, do: @tries

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.before_transaction(&sent/1)
    |> Changeset.after_action(&counted/2)
  end

  defp counted(_changeset, %{test: false, failure: failure} = delivery) when failure != :off do
    case {delivery.state, webhook(delivery)} do
      {:sent, %{lost_in_a_row: lost} = webhook} when lost > 0 -> note(webhook, :system_arrived)
      {:lost, %{} = webhook} -> note(webhook, :system_lost)
      _goes_on -> :ok
    end

    {:ok, delivery}
  end

  defp counted(_changeset, delivery), do: {:ok, delivery}

  defp note(%{site_id: site_id} = webhook, action) do
    webhook
    |> Changeset.for_update(action, %{}, tenant: site_id, authorize?: false)
    |> Ash.update!()
  end

  defp sent(%{data: %{state: :waiting} = delivery} = changeset) do
    try = delivery.tries + 1
    webhook = webhook(delivery)

    facts =
      if webhook && webhook.on,
        do: Sending.try(delivery, webhook, "#{try} of #{@tries}"),
        else: %{failure: :off}

    Changeset.force_change_attributes(
      changeset,
      Map.merge(%{tries: try, tried_at: DateTime.utc_now()}, after_try(facts, try))
    )
  end

  defp sent(changeset), do: changeset

  defp webhook(%{webhook_id: id, site_id: site_id}) do
    case Ash.get(Webhook, id, tenant: site_id, authorize?: false, error?: false) do
      {:ok, webhook} -> webhook
      {:error, _not_read} -> nil
    end
  end

  defp after_try(%{failure: nil} = facts, _try),
    do: Map.merge(facts, %{state: :sent, next_try_at: nil})

  defp after_try(%{failure: failure} = facts, try) when failure in @final or try >= @tries,
    do: Map.merge(facts, %{state: :lost, next_try_at: nil})

  defp after_try(facts, try) do
    wait = Enum.at(@waits, try - 1)
    Map.put(facts, :next_try_at, DateTime.add(DateTime.utc_now(), wait, :second))
  end
end
