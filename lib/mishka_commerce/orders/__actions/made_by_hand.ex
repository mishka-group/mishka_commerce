# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Actions.MadeByHand do
  @moduledoc "Places an order a person of the store makes. What cannot be sold is refused with a sentence at its lines."

  use Ash.Resource.Actions.Implementation

  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.Orders.Placing

  @impl true
  def run(%{tenant: site_id, arguments: %{id: id, snapshot: snapshot} = given}, _opts, %{
        actor: actor
      }) do
    opts = [tenant: site_id, actor: actor, way: given[:way], paid_before: given[:paid_before]]

    case Placing.by_hand(id, snapshot, opts) do
      {:refuse, sentence} ->
        {:error, InvalidChanges.exception(fields: [:lines], message: sentence)}

      answer ->
        answer
    end
  end
end
