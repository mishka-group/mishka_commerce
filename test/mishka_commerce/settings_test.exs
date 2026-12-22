# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.SettingsTest do
  # Not async: a setting is read back by a process of the node.
  use MishkaCommerce.DataCase, async: false

  alias MishkaCommerce.{Limits, Plugins, Settings, Test}

  setup do
    %{store: Test.store()}
  end

  test "the core lists none of our keys on its own page" do
    assert ["commerce.", "commerce.plugin." | _areas] = Enum.map(Settings.definitions(), & &1.key)
    refute Enum.any?(Settings.definitions(), & &1.visible)
  end

  test "only its settings' keeper writes a store's key, and only on their store", %{store: store} do
    keeper = Test.actor(store, ["admin:dashboard:commerce:settings"])
    other = Test.store()

    assert {:ok, 5} = put_as(keeper, "commerce.test.days", 5, store)
    assert MishkaCmsCore.Settings.get("commerce.test.days", 1, store.site.id) == 5
    assert MishkaCmsCore.Settings.get("commerce.test.days", 1, other.site.id) == 1

    assert {:error, _packer} = put_as(Test.actor(store, :packer), "commerce.test.days", 6, store)
    assert {:error, _elsewhere} = put_as(keeper, "commerce.test.days", 6, other)
    assert {:error, _extend} = put_as(keeper, "commerce.plugin.test.on", true, store)
  end

  defp put_as(actor, key, value, %{site: site}) do
    MishkaCmsCore.Settings.put_as(actor, key, value,
      site_id: site.id,
      source: :extension,
      category: "commerce"
    )
  end

  test "a key no area defined is a mistake, and a plugin keeps its own", %{store: store} do
    %{site: site} = store
    extender = Test.actor(store, ["admin:dashboard:commerce:extend"])

    assert {:error, :unknown_setting} = Settings.put(extender, "commerce.orders.nope", 1, site.id)
    assert Settings.get("commerce.orders.nope", site.id) == nil

    assert {:ok, 7} = Settings.put(extender, "commerce.plugin.test.days", 7, site.id)
    assert Settings.get("commerce.plugin.test.days", site.id) == 7
  end

  test "only who may extend the store turns a plugin's switch, and its pages hear it", %{
    store: %{site: site} = store
  } do
    refused = Test.actor(store, ["admin:dashboard:commerce:settings"])
    allowed = Test.actor(store, ["admin:dashboard:commerce:extend"])
    Test.listen(store, "plugins")

    assert {:error, _forbidden} = Plugins.switch(refused, "test.switch", false, site.id)
    assert Plugins.on?("test.switch", site.id)
    assert {:ok, false} = Plugins.switch(allowed, "test.switch", false, site.id)
    refute Plugins.on?("test.switch", site.id)
    assert_receive {:commerce, "plugins", :switched, %{id: "test.switch"}}
  end

  test "an install of one's own has no cap", %{store: %{site: site}} do
    refute Limits.cloud?()
    assert Limits.allowed?(site.id, :product)
    assert Limits.meters(site.id) == []
    assert {Limits.plan(site.id), Limits.coming(site.id)} == {"self_hosted", nil}
  end
end
