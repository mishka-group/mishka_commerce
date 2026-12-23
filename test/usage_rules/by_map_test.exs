# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.ByMapTest do
  use MishkaCommerce.Test.PluginCase, plugin: MyShop.ByMap, async: true

  import MishkaCommerce.Test.{Delivery, World}

  alias MishkaCommerce.Test

  test "a buyer near the shop is offered the store's own delivery" do
    world =
      world()
      |> store(:kiln)
      |> person(:owner)
      |> zone(:here, ["US"])
      |> near(by: :distance, distance: 5)

    Test.plug_in(store(world), MyShop.ByMap)

    assert [{"Local delivery", "5.00"}] =
             prices(offers(world, country: "US", postcode: "97214"))

    assert [] = prices(offers(world, country: "US", postcode: "97230"))
  end
end
