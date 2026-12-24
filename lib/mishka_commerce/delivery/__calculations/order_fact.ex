# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Calculations.OrderFact do
  @moduledoc """
  One fact of the order of a parcel that who packs has to know, such as its number: `{OrderFact, of: :number}`. The order itself needs a permission of its own, for
  what the buyer paid is in it.
  """

  use Ash.Resource.Calculation

  require Ash.Query

  alias MishkaCommerce.Orders.Order

  @facts [:number, :state, :stage, :payment_state, :paid_at, :slip_lines]

  @impl true
  def init(opts),
    do:
      if(opts[:of] in @facts, do: {:ok, opts}, else: {:error, "of: is one of #{inspect(@facts)}"})

  @impl true
  def load(_query, _opts, _context), do: [:order_id]

  @impl true
  def calculate(parcels, opts, _context) do
    ids = parcels |> Enum.map(& &1.order_id) |> Enum.uniq()

    facts =
      Order
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.select([:id, opts[:of]])
      |> Ash.Query.set_context(%{shared: %{private: %{multitenancy: :bypass_all}}})
      |> Ash.read!(authorize?: false)
      |> Map.new(&{&1.id, Map.fetch!(&1, opts[:of])})

    Enum.map(parcels, &facts[&1.order_id])
  end
end
