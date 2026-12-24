# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Calculations.GoesTo do
  @moduledoc """
  The name and the address on the label of a parcel, from its order as it is now, for who packs and may not open the order. The email and the phone of the buyer are not
  in it.
  """

  use Ash.Resource.Calculation

  require Ash.Query

  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Orders.Order

  @fields [:name, :company, :line1, :line2, :city, :region, :postcode, :country]

  @impl true
  def load(_query, _opts, _context), do: [:order_id, :site_id]

  @impl true
  def calculate(parcels, _opts, _context) do
    ids = parcels |> Enum.map(& &1.order_id) |> Enum.uniq()

    orders =
      Order
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.select([:id, :ship_to, :customer_name])
      |> Ash.Query.set_context(%{shared: %{private: %{multitenancy: :bypass_all}}})
      |> Ash.read!(authorize?: false)
      |> Map.new(&{&1.id, &1})

    Enum.map(parcels, &(orders[&1.order_id] |> of()))
  end

  @doc "What the label of an order says, its names as atoms. Without a name in the address it is the customer's."
  @spec of(struct() | nil) :: %{atom() => String.t()}
  def of(nil), do: %{}

  def of(%{ship_to: ship_to, customer_name: customer}) do
    said =
      for name <- @fields,
          value = Shapes.at(ship_to, name),
          value != "",
          into: %{},
          do: {name, value}

    if customer in [nil, ""], do: said, else: Map.put_new(said, :name, customer)
  end
end
