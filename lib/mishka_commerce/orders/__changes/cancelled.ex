# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.Cancelled do
  @moduledoc """
  Ends an order: what it kept on the shelf is for sale again, its discounts may be used again, and the store credit it was paid with
  is the customer's again, less what a refund of the order returned as credit already. An order that still has the
  buyer's money is refused, so nobody ends one and forgets to pay back. What was opened to pay it is ended with it
  (`MishkaCommerce.Pay.order_ended/2`), so what a buyer pays a moment later is never the order's.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.{Buyers, Offers, Pay, Stock}
  alias MishkaCommerce.Orders.{Counting, Signals}

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.before_action(&ended/1)
    |> Changeset.after_action(&freed/2)
  end

  defp ended(%{valid?: false} = changeset), do: changeset

  defp ended(%{data: %{id: id, site_id: site_id} = order} = changeset) do
    if holds_money?(order) do
      Changeset.add_error(changeset,
        field: :state,
        message: dgettext("errors", "Give the buyer's money back first.")
      )
    else
      :ok = Pay.order_ended(site_id, id)

      changeset
      |> Changeset.force_change_attributes(%{ended_at: DateTime.utc_now(), held_at: nil})
      |> AshStateMachine.transition_state(:ended)
    end
  end

  defp holds_money?(%{id: id, site_id: site_id} = order) do
    figures = Pay.figures(site_id, id, Counting.total(order))
    kept = figures.paid.minor - figures.refunded.minor - figures.going_back.minor
    kept > 0 or Counting.held?(order)
  end

  defp freed(changeset, %{id: id, site_id: site_id, test: test} = order) do
    signal = %{order_id: id, test: test, at: order.ended_at}

    with {:ok, _returned} <- Buyers.return_credit(id, site_id),
         {:ok, _given_back} <- Offers.give_back(id, site_id),
         :ok <- Stock.release(site_id, order: id),
         :ok <- Ash.Signals.emit(changeset, Signals, :order_ended, signal, authorize?: false) do
      {:ok, order}
    end
  end
end
