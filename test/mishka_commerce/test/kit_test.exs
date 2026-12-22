# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.KitTest do
  use MishkaCommerce.Test.Case, async: true

  alias MishkaCommerce.{Permissions, Plugins, Test}
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaCommerce.Test.Hooks

  test "a person holds what their role says, stored as the CMS stores it" do
    store = Test.store()

    for {role, names} <- [{:owner, ["admin:dashboard:commerce:*"]} | Permissions.roles()] do
      actor = Test.actor(store, role)

      stored =
        Ash.load!(%{actor | permissions: %Ash.NotLoaded{}}, :permissions, authorize?: false)

      assert Enum.sort(Enum.map(stored.permissions, & &1.name)) == Enum.sort(names)
      assert Enum.sort_by(actor.permissions, & &1.name) |> Enum.map(& &1.name) == Enum.sort(names)
    end
  end

  test "a name of a test's own is made for it" do
    store = Test.store()

    assert %{permissions: [%{name: "admin:dashboard:kit"}]} =
             Test.actor(store, ["admin:dashboard:kit"])
  end

  test "a plugin is in for its store alone, and both may have it" do
    [store, other] = [Test.store(), Test.store()]
    Test.plug_in(store, Hooks.FlatRate)
    refute Plugins.on?(Hooks.FlatRate, other.site.id)

    Test.plug_in(other, Hooks.FlatRate)
    assert Plugins.on?(Hooks.FlatRate, store.site.id)
    assert Plugins.on?(Hooks.FlatRate, other.site.id)
  end

  test "a payment provider is answered by the test, with the store's keys" do
    store = Test.store()
    keys = %{secret_key: "sk_test_kit"}
    Test.stub_pay(store, "stripe", keys, &Req.Test.json(&1, %{"id" => "pi_1"}))

    assert {:ok, %{secret_key: "sk_test_kit"}} =
             MishkaPay.Credentials.fetch("stripe", "commerce:#{store.site.id}:test")

    assert %{body: %{"id" => "pi_1"}} =
             Req.get!("https://pay.test", plug: {Req.Test, MishkaPay.Client})
  end

  test "a row is made in the store it is asked for, by its own action" do
    site = MishkaCmsCore.Test.Factory.create_site!()
    row = create!(%{site: site}, StoreProfile, %{order_prefix: "KIT"})
    assert %{order_prefix: "KIT", state: :setting_up} = row
    assert row.site_id == site.id
    refute unique("Mug") == unique("Mug")
  end
end
