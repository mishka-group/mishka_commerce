# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.PointsTest do
  use MishkaCommerce.Test.Case, async: true

  alias MishkaCommerce.{Plugins, Test}

  test "each store fills in its own" do
    kiln = world() |> store(:kiln) |> plug_in(MyShop.Points) |> person(:owner)
    values = %{"rate" => 9}

    assert_ok(
      act(
        kiln,
        "saves",
        &MishkaCommerce.keep_plugin_settings(%{plugin: "my_shop.points", values: values}, as(&1))
      )
    )

    assert %{rate: 9} = Plugins.settings(MyShop.Points, site_id(kiln))
    assert %{rate: 5} = Plugins.settings(MyShop.Points, Test.store().site.id)
  end
end
