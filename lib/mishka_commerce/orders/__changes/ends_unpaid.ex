# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.EndsUnpaid do
  @moduledoc """
  Ends an order whose first money never came (`MishkaCommerce.Orders.Unpaid`). The order is read again and locked, so one that
  was paid or put on hold a moment before stays. In a store that wants to wait by now it only stops being asked about.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Orders.Changes.{Cancelled, Happened, Now}
  alias MishkaCommerce.Orders.{Order, Unpaid}

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.before_action(&(&1 |> Now.locked() |> decided()))
    |> Changeset.after_action(&written/2)
  end

  defp decided(%{data: %{site_id: site_id} = order} = changeset) do
    %{overdue: overdue?} = Ash.load!(order, :overdue, tenant: site_id, authorize?: false)

    cond do
      not Unpaid.ends?(site_id) -> Changeset.force_change_attribute(changeset, :unpaid_until, nil)
      overdue? -> Cancelled.ended(changeset)
      true -> changeset
    end
  end

  defp written(changeset, %Order{state: :ended} = order) do
    with {:ok, order} <- Cancelled.freed(changeset, order),
         {:ok, _event} <- Happened.write(order, :cancelled, about(order)),
         do: {:ok, order}
  end

  defp written(_changeset, order), do: {:ok, order}

  defp about(%{__metadata__: metadata}) do
    facts = Map.put(Map.get(metadata, :facts, %{}), "what", "unpaid")
    Map.put(Happened.done_by(nil), :facts, facts)
  end
end
