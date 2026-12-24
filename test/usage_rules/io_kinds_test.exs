# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.TabFileTest do
  use MishkaCommerce.Test.IoFormatCase, plugin: MyShop.TabFile, async: true
end

defmodule MyShop.WarehouseTest do
  use MishkaCommerce.Test.IoSourceCase, plugin: MyShop.Warehouse, async: true

  import MishkaCommerce.Test.{Catalogue, Io, Stock, World}

  test "the stock is what the warehouse counted" do
    world =
      world()
      |> store(:kiln)
      |> plug_in(MyShop.Warehouse)
      |> person(:owner)
      |> live(:mug, variants: [%{price: "28.00", sku: "MUG-1"}])
      |> stocked(:mug, 5)

    asked = %{task: :import, list: "stock", source: "my_shop.warehouse", find_by: "sku"}
    run = MishkaCommerce.start_run!(asked, as(world)) |> work(world)

    assert %{state: :done, updated: 1, wrong: 0} = run
    assert %{on_shelf: 12} = shelf(world, :mug)
  end
end
