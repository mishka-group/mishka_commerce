# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.WonBack do
  @moduledoc """
  Counts a left cart as won back once it is an order: one that got a reminder, or whose link was followed. A buyer may have followed the link on
  another device, where they have a cart of their own by then: it says which one it came from (`from_cart_id`), and that one is won.

  It stands on what the shop never loses (`MishkaCommerce.Extend.Happening`), and hears the same order twice without counting it twice.
  """

  @behaviour MishkaCommerce.Extend.Happening

  require Ash.Query

  alias MishkaCommerce.Carts.{Cart, Reminding, Rows}
  alias MishkaCommerce.Extend.Happening

  @placed "order.placed"

  @impl true
  def waits?(event, _site_id), do: event == @placed

  @impl true
  def happened(%Happening{event: @placed, record_id: order_id, site_id: site_id}) do
    with %{} = cart <- bought(order_id, site_id),
         %{won_at: nil} = left <- Reminding.of(cart.from_cart_id || cart.id, site_id),
         true <- cart.from_cart_id != nil or left.reminders != [],
         do: Rows.update!(left, :system_win, %{won_order_id: order_id})

    :ok
  end

  def happened(%Happening{}), do: :ok

  defp bought(order_id, site_id) do
    Cart
    |> Ash.Query.filter(order.id == ^order_id and not order.test)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end
end
