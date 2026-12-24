# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Calculations.AboutOrder do
  @moduledoc """
  What who answers a return has to know of its order, while the order itself needs a permission of its own: its number, the name and
  the town of the buyer, and when it was placed. The email and what was paid are not in it.
  """

  use Ash.Resource.Calculation

  require Ash.Query

  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Orders.Order

  @impl true
  def load(_query, _opts, _context), do: [:order_id]

  @impl true
  def calculate(returns, _opts, _context) do
    ids = returns |> Enum.map(& &1.order_id) |> Enum.uniq()

    orders =
      Order
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.select([:id, :number, :customer_name, :ship_to, :placed_at])
      |> Ash.Query.set_context(%{shared: %{private: %{multitenancy: :bypass_all}}})
      |> Ash.read!(authorize?: false)
      |> Map.new(&{&1.id, about(&1)})

    Enum.map(returns, &Map.get(orders, &1.order_id, %{}))
  end

  defp about(order) do
    %{
      number: order.number,
      name: if(order.customer_name in [nil, ""], do: nil, else: order.customer_name),
      city: Shapes.at(order.ship_to, :city),
      country: Shapes.at(order.ship_to, :country),
      placed_at: order.placed_at
    }
  end
end
