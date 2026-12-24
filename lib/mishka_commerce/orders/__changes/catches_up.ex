# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.CatchesUp do
  @moduledoc """
  Brings an order that was on hold to where its parcels are by now: the courier does not wait for a hold (`MishkaCommerce.Delivery.Follow`). It happened already, so
  nobody is asked.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Follow
  alias MishkaCommerce.Orders.Order

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.after_action(changeset, fn _changeset, %{id: id, site_id: site_id} = order ->
      with :ok <- Follow.follow(id, site_id, :told, nil),
           %{step_key: key} when key != order.step_key <-
             Ash.get!(Order, id, tenant: site_id, authorize?: false) do
        {:ok, Ash.get!(Order, id, tenant: site_id, authorize?: false)}
      else
        {:error, error} -> {:error, error}
        _where_it_was -> {:ok, order}
      end
    end)
  end
end
