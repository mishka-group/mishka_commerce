# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.TellTheCatalogueTest do
  use MishkaCommerce.Test.PluginCase, plugin: MyShop.TellTheCatalogue, async: true

  import MishkaCommerce.Test.{Assertions, Catalogue, World}

  test "a product that goes live queues one job" do
    world()
    |> store(:kiln)
    |> person(:owner)
    |> plug_in(MyShop.TellTheCatalogue)
    |> draft(:mug)
    |> act("publishes the mug", &MishkaCommerce.publish_product(thing(&1, :mug), as(&1)))
    |> assert_told(MishkaCommerce.Events.product_published())
    |> then(&assert_job(&1, MyShop.CatalogueJob, %{"product_id" => thing(&1, :mug).id}))
  end
end
