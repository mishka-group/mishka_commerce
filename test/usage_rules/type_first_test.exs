# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.TypeFirstTest do
  use MishkaCommerce.Test.PluginCase,
    plugin: MyShop.TypeFirst,
    payload: %{product: %{type: nil}},
    async: true

  import MishkaCommerce.Test.{Assertions, Catalogue, World}

  test "a product with no type stays a draft" do
    world()
    |> store(:kiln)
    |> person(:owner)
    |> plug_in(MyShop.TypeFirst)
    |> draft(:mug)
    |> assert_unchanged(&act(&1, "publishes the mug", fn world -> publish(world) end))
    |> assert_refused("Say what type it is.")
  end

  defp publish(world), do: MishkaCommerce.publish_product(thing(world, :mug), as(world))
end
