# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Changes.Leave do
  @moduledoc """
  Marks a cart as left, once nobody pressed in it for as long as the store says (`MishkaCommerce.Carts.Recovery`): since when, what it was worth at
  the prices it was filled at, whose it is and when its first reminder is due. It keeps `updated_at`, which is the last press of the buyer.
  """

  use Ash.Resource.Change

  import Ash.Expr

  alias Ash.Changeset
  alias MishkaCommerce.Carts.{Recovery, Reminding}

  @impl true
  def change(changeset, _opts, _context), do: Changeset.before_action(changeset, &left/1)

  defp left(%{data: %{updated_at: touched, site_id: site_id} = cart} = changeset) do
    changeset = Changeset.atomic_update(changeset, :updated_at, expr(updated_at))

    if DateTime.diff(DateTime.utc_now(), touched, :minute) >= Recovery.left_after(site_id),
      do: Changeset.force_change_attributes(changeset, facts(cart)),
      else: changeset
  end

  defp facts(%{site_id: site_id, updated_at: touched} = cart) do
    cart = Ash.load!(cart, [:lines, :reminders], tenant: site_id, authorize?: false)
    customer = Reminding.customer(cart)
    writes? = cart.email not in [nil, ""] and Reminding.agreed?(cart)
    due = Recovery.next(Recovery.steps(site_id), touched, cart.reminders)

    %{
      left_at: touched,
      units: Enum.sum_by(cart.lines, & &1.quantity),
      goods_worth: worth(cart.lines),
      name: Reminding.name(cart, customer),
      writes: writes?,
      remind_at: if(writes? and due != nil, do: elem(due, 1))
    }
  end

  defp worth(lines) do
    case Enum.filter(lines, & &1.price) do
      [] ->
        nil

      [%{price: %{currency: currency}} | _more] = priced ->
        for %{price: %{currency: ^currency} = price, quantity: quantity} <- priced,
            reduce: Money.zero(currency),
            do: (sum -> Money.add!(sum, Money.mult!(price, quantity)))
    end
  end
end
