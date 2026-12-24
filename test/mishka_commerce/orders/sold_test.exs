# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.SoldTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers, only: [customer: 2]
  import MishkaCommerce.Test.Sales

  alias MishkaCommerce.Orders.Sold

  setup do
    world = world() |> store(:kiln) |> customer(:noura)
    %{world: world, id: thing(world, :noura).id}
  end

  defp of(world, id), do: plain(Sold.to_buyer(id, "USD", site_id(world)))

  test "an order counts in what is usual once the store has money of it", context do
    %{world: world, id: id} = context
    assert %{orders: 0, spent: "0.00", average: nil} = of(world, id)

    waits = sold(world, :waits, customer_id: id, costs: "77.00", paid: false)
    assert %{orders: 1, spent: "0.00", average: nil} = of(waits, id)

    paid = sold(waits, :paid, customer_id: id, costs: "215.00")
    assert %{orders: 2, spent: "215.00", average: "215.00"} = of(paid, id)

    pay(paid, thing(paid, :waits), "15.00")
    assert %{orders: 2, spent: "230.00", average: "115.00"} = of(paid, id)
  end

  test "an order whose money all went back is not a usual one", %{world: world, id: id} do
    world =
      world
      |> sold(:kept, customer_id: id, costs: "40.00")
      |> sold(:back, customer_id: id, costs: "60.00")

    back = %{refunded: thing(world, :back).total}
    Ash.Seed.update!(now(world, :back), back, tenant: site_id(world))
    assert %{orders: 2, spent: "40.00", average: "40.00"} = of(world, id)
  end
end
