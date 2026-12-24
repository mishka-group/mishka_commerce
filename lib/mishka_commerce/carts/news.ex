# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.News do
  @moduledoc """
  Writes down the yes to news a buyer gave at the checkout, once their order is there and they are a customer, with the very words that
  stood beside the box. A cart nobody finished gives no yes, and a server that stops in between loses none
  (`MishkaCommerce.Extend.Happening`).
  """

  @behaviour MishkaCommerce.Extend.Happening

  require Ash.Query

  alias MishkaCommerce.Buyers
  alias MishkaCommerce.Carts.{Cart, Form}
  alias MishkaCommerce.Extend.Happening

  @placed "order.placed"

  @impl true
  def waits?(event, site_id), do: event == @placed and Form.rules(site_id).newsletter

  @impl true
  def happened(%Happening{event: @placed, record_id: order_id, site_id: site_id}) do
    scope = [tenant: site_id, authorize?: false]

    with %{agreed_to: "" <> words, order: %{customer_id: "" <> customer_id}} <-
           cart(order_id, scope),
         {:ok, customer} <- MishkaCommerce.get_customer(customer_id, scope),
         false <- Buyers.agreed?(customer, :email),
         do: {:ok, _yes} = Buyers.agree(customer, :email, :checkout, words)

    :ok
  end

  def happened(%Happening{}), do: :ok

  defp cart(order_id, scope) do
    Cart
    |> Ash.Query.filter(order.id == ^order_id)
    |> Ash.Query.load(:order)
    |> Ash.read_one!(scope)
  end
end
