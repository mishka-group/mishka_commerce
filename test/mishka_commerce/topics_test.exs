# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.TopicsTest do
  use MishkaCommerce.DataCase, async: true

  alias MishkaCommerce.{Test, Topics}

  test "news of a store reaches its pages and a master's on All stores, not another store's" do
    [here, there] = [Ash.UUID.generate(), Ash.UUID.generate()]
    Topics.subscribe(["orders", "stock"], here)
    Topics.subscribe("orders", nil)

    Topics.tell("orders", :placed, 1, here)
    assert_receive {:commerce, "orders", :placed, %{id: 1, site_id: ^here}}
    assert_receive {:commerce, "orders", :placed, %{id: 1, site_id: ^here}}

    Topics.tell("orders", :placed, 2, there)
    assert_receive {:commerce, "orders", :placed, %{id: 2, site_id: ^there}}
    refute_received {:commerce, _, _, _}
  end

  test "a resource's write is told on its area with ids only, and to its table on the endpoint" do
    %{site: site, profile: profile} = store = Test.store()
    Test.listen(store, "store")
    MishkaCommerce.TestEndpoint.subscribe("commerce:store_profile:#{site.id}:updated")
    MishkaCommerce.TestEndpoint.subscribe("commerce:store_profile:updated")

    MishkaCommerce.update_store_profile!(profile, %{legal_name: "Kiln Ltd", address: "1 Clay St"},
      actor: Test.actor(store, :shop_manager)
    )

    assert_receive {:commerce, "store", :changed, about}
    assert about == %{id: profile.id, site_id: site.id}
    assert_receive %Phoenix.Socket.Broadcast{topic: "commerce:store_profile:updated"}
    assert_receive %Phoenix.Socket.Broadcast{topic: "commerce:store_profile:" <> _}
  end
end
