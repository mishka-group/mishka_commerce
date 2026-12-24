# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Calculations.ToPack do
  @moduledoc """
  What whoever packs has to know of an order (`MishkaCommerce.Delivery.ToSend`): the pieces it is sent in with how many of each nobody packed yet, where it goes in a few
  words, how it is sent, and what is still to come. No price is in it.
  """

  use Ash.Resource.Calculation

  require Ash.Query

  alias MishkaCommerce.Delivery.Calculations.GoesTo
  alias MishkaCommerce.Delivery.{Couriers, ShipmentLine}
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Orders.OrderLine

  @impl true
  def load(_query, _opts, _context),
    do: [:site_id, :delivery, :ship_to, :customer_name, parcels: [:lines]]

  @impl true
  def calculate(orders, _opts, _context) do
    lines = lines(Enum.map(orders, & &1.id))
    Enum.map(orders, &facts(&1, Map.get(lines, &1.id, [])))
  end

  defp lines(ids) do
    OrderLine
    |> Ash.Query.filter(order_id in ^ids and delivered)
    |> Ash.Query.select([:id, :order_id, :quantity, :delivered | ShipmentLine.kept()])
    |> Ash.Query.sort(position: :asc)
    |> Ash.Query.set_context(%{shared: %{private: %{multitenancy: :bypass_all}}})
    |> Ash.read!(authorize?: false)
    |> Enum.group_by(& &1.order_id)
  end

  defp facts(%{delivery: delivery} = order, lines) do
    left = MishkaCommerce.Delivery.Helpers.Parcels.left(lines, order.parcels)
    to = GoesTo.of(order)
    pickup = Shapes.at(delivery, :pickup)

    pieces =
      for line <- lines do
        line
        |> Map.take([:id, :quantity | ShipmentLine.kept()])
        |> Map.put(:left, max(left[line.id], 0))
      end

    %{
      pieces: pieces,
      left: Enum.sum_by(pieces, & &1.left),
      to: to,
      pickup: Shapes.at(pickup, :name),
      way: Shapes.at(delivery, :name),
      picked: Couriers.picked(delivery)
    }
  end
end
