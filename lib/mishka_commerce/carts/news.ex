# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.News do
  @moduledoc """
  Writes down the yes to news a buyer gave at the checkout, once their order is there and they are a customer
  (`c:MishkaCommerce.Area.listeners/0`), with the very words that stood beside the box. A cart nobody finished gives no yes.
  """

  require Ash.Query

  alias MishkaCommerce.{Buyers, Events}
  alias MishkaCommerce.Carts.Cart

  @doc "Hears of an order that was placed."
  @spec heard(String.t(), map(), String.t()) :: :ok
  def heard(notice, %{order: %{id: id, customer_id: "" <> customer_id}}, site_id) do
    if notice == Events.order_placed() do
      scope = [tenant: site_id, authorize?: false]

      with %{agreed_to: "" <> words} <-
             Cart |> Ash.Query.filter(order.id == ^id) |> Ash.read_one!(scope),
           {:ok, customer} <- MishkaCommerce.get_customer(customer_id, scope),
           do: {:ok, _yes} = Buyers.agree(customer, :email, :checkout, words)
    end

    :ok
  end

  def heard(_another_notice, _payload, _site_id), do: :ok
end
