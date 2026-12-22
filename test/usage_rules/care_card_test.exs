# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.CareCardTest do
  use MishkaCommerce.Test.PluginCase, plugin: MyShop.CareCard, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  test "it stands beside a product", %{store: store} do
    clerk = MishkaCommerce.Test.actor(store, ["admin:dashboard:commerce:catalogue"])

    drawn =
      render_component(&MishkaCommerceWeb.Slots.place/1,
        name: MishkaCommerce.Events.product_side(),
        user: clerk,
        about: %{}
      )

    assert drawn =~ "my-shop-care"
  end
end
