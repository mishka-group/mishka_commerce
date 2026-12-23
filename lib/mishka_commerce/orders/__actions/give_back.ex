# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Actions.GiveBack do
  @moduledoc """
  A person gives money of an order back (`MishkaCommerce.Orders.GivingBack.give/3`), or cancels it with all its money
  (`cancel: true`). Answers the order as it is after that.
  """

  use Ash.Resource.Actions.Implementation

  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.Orders.GivingBack

  @impl true
  def run(%{tenant: site_id, arguments: given}, opts, %{actor: actor}) do
    with {:ok, order} <- GivingBack.order(given.order_id, site_id),
         {:ok, _done} <- done(opts[:cancel], order, given, actor) do
      GivingBack.order(order.id, site_id)
    else
      {:error, "" <> sentence} ->
        {:error, InvalidChanges.exception(fields: [:amount_minor], message: sentence)}

      {:error, error} ->
        {:error, error}
    end
  end

  defp done(true, order, given, actor),
    do: GivingBack.cancel(order, given[:why], tenant: order.site_id, actor: actor)

  defp done(_give, order, given, actor) do
    about = %{press: given.press, by: actor && actor.id, note: given[:why]}
    GivingBack.give(order, given[:amount_minor], about)
  end
end
