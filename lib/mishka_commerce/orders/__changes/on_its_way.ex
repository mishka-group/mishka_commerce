# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.OnItsWay do
  @moduledoc """
  Brings an order that waited for more than its money to the step Paid, when the money is there already
  (`MishkaCommerce.Orders.Counting.on_its_way/1`): one that was paid while it was on hold, or that a person let go on.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Orders.Counting

  @impl true
  def change(changeset, _opts, _context),
    do: Changeset.after_action(changeset, fn _changeset, order -> Counting.on_its_way(order) end)
end
