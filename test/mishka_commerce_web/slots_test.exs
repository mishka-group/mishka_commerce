# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.SlotsTest do
  use MishkaCommerce.DataCase, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaCommerce.{Events, Test}
  alias MishkaCommerce.Test.Hooks
  alias MishkaCommerceWeb.Slots

  setup do
    store = Test.store()
    %{store: store, clerk: Test.actor(store, ["admin:dashboard:commerce:order"])}
  end

  test "a place with no part draws nothing", %{clerk: clerk} do
    # No plugin of the suite has a part here.
    empty = Events.customer_side()

    assert Slots.parts(empty, clerk) == []
    html = render_component(&Slots.place/1, name: empty, user: clerk, about: %{})
    assert String.trim(html) == ""
  end

  test "a plugin's part is there for who may see it, where its plugin is on", %{
    store: store,
    clerk: clerk
  } do
    Test.plug_in(store, Hooks.SideCard)
    keys = fn user, about -> Enum.map(Slots.parts(Events.order_side(), user, about), & &1.key) end

    assert keys.(clerk, %{}) == ["test.side_card"]
    assert keys.(clerk, %{hide: true}) == []
    assert keys.(Test.actor(store, :nobody), %{}) == []

    Test.switch!(store, "test.side_card", false)
    assert keys.(clerk, %{}) == []
  end
end
