# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.PluginsTest do
  use MishkaCommerce.Test.Case, async: true

  alias MishkaCommerce.{Events, Failure, PluginRun, Plugins, Slot, TestLoyalty}
  alias MishkaCommerce.Extend.{Health, Installed, Points, Runs}
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Plugin.FlowStep

  @key TestLoyalty.key()
  @keeper ["admin:dashboard:commerce:extend"]

  defp shop(name \\ :plain),
    do: name |> with_loyalty() |> person(:keeper, @keeper)

  defp with_loyalty(name) do
    world = store(world(), name)
    Enum.each(TestLoyalty.modules(), &plug_in(world, &1))
    world
  end

  defp row(world, id \\ @key), do: Enum.find(MishkaCommerce.plugins!(as(world)), &(&1.id == id))

  defp drawn(world) do
    ask = %{
      page: "commerce.orders",
      kind: :filter,
      parts: [],
      context: %{site_id: site_id(world)}
    }

    {:reply, %{parts: parts}} = Slot.join(TestLoyalty.Filter, ask)
    Enum.map(parts, & &1.key)
  end

  test "several modules of one key are one plugin, with what each adds, in its own words and mark" do
    row = row(shop())
    assert row.name == "Loyalty points"
    assert row.maker == "Test Shop"
    assert %{icon: "gift", colour: "#fdf3dc", ink: "#8a5a00", image: nil} = row.mark

    assert Enum.sort(Enum.map(row.parts, & &1.event)) ==
             Enum.sort([
               Events.order_paid(),
               Events.order_steps(),
               Events.orders_filters(),
               Events.module_side(),
               Events.order_before_place()
             ])

    assert Enum.all?(row.parts, & &1.started)
    assert [%{on: true}] = row.stores
  end

  test "off in one store all its parts are gone there, and another store keeps them" do
    world = shop()
    other = :other |> shop()
    assert TestLoyalty.Step in Plugins.all(FlowStep, site_id(world))
    assert drawn(world) == ["test_shop.loyalty_filter"]

    assert_ok(act(world, "turns it off", &Plugins.switch(person(&1), @key, false, site_id(&1))))
    refute TestLoyalty.Step in Plugins.all(FlowStep, site_id(world))
    assert drawn(world) == []
    assert [%{on: false}] = row(world).stores

    assert {:ok, _asked} =
             PluginRun.ask(Events.order_before_place(), %{order: :broken}, site_id(world))

    assert TestLoyalty.Step in Plugins.all(FlowStep, site_id(other))
    assert drawn(other) == ["test_shop.loyalty_filter"]
    assert [%{on: true}] = row(other).stores
  end

  test "who may not turn a plugin is refused, before any plugin is asked" do
    world = shop()
    test = self()

    answer(world, Events.extend_before_switch_off(), fn payload ->
      send(test, :asked)
      {:ok, payload}
    end)

    packer = person(world, :packer)

    assert_refused(
      act(packer, "turns it off", &Plugins.switch(person(&1), @key, false, site_id(&1)))
    )

    refute_received :asked
    assert Plugins.on?(TestLoyalty.Step, site_id(world))
    assert MishkaCommerce.plugins!(as(packer)) == []

    other = shop(:other)
    assert {:error, _no} = Plugins.switch(person(world), @key, false, site_id(other))
  end

  test "without a store nothing is turned, so no press turns it off everywhere" do
    world = shop()
    master = person(person(world, :master))

    for nowhere <- [nil, ""],
        do: assert({:error, "Pick a store first."} = Plugins.switch(master, @key, false, nowhere))

    assert Plugins.on?(TestLoyalty.Step, site_id(world))
  end

  test "asked by its key, a plugin answers as its modules do" do
    world = shop()
    assert Plugins.on?(@key, site_id(world)) == Plugins.on?(TestLoyalty.Step, site_id(world))
    Plugins.switch(person(world), @key, false, site_id(world))
    refute Plugins.on?(@key, site_id(world))
  end

  test "another plugin may hold it on, with a reason" do
    world = shop()
    no = "Ten orders wait for their points."
    answer(world, Events.extend_before_switch_off(), fn _payload -> {:refuse, no} end)

    assert_refused(
      act(world, "turns it off", &Plugins.switch(person(&1), @key, false, site_id(&1))),
      no
    )

    assert Plugins.on?(TestLoyalty.Step, site_id(world))
    assert_ok(act(world, "turns it on", &Plugins.switch(person(&1), @key, true, site_id(&1))))
  end

  defmodule Stubborn do
    @moduledoc "Fails at the very question that turns it off."
    use MishkaCommerce.Plugin.Question,
      on: MishkaCommerce.Events.extend_before_switch_off(),
      key: "test_shop.stubborn",
      label: "Stubborn",
      summary: "Breaks when it is turned off."

    @impl true
    def ask(payload, _site_id), do: Map.fetch!(payload, :nothing_like_it)
  end

  defmodule Ground do
    @moduledoc "Another part of the shop stands on it."
    use MishkaCommerce.Plugin.Notice,
      on: MishkaCommerce.Events.order_paid(),
      key: "test_shop.ground",
      label: "Ground",
      summary: "Stays on.",
      always_on: true

    @impl true
    def heard(_payload, _site_id), do: :ok
  end

  test "a broken plugin can be turned off, and holds every other one until it is" do
    world = :plain |> with_loyalty() |> plug_in(Stubborn) |> person(:keeper, @keeper)

    assert_refused(
      act(world, "turns another off", &Plugins.switch(person(&1), @key, false, site_id(&1)))
    )

    stubborn = "test_shop.stubborn"

    assert_ok(
      act(world, "turns it off", &Plugins.switch(person(&1), stubborn, false, site_id(&1)))
    )

    refute Plugins.on?(Stubborn, site_id(world))

    assert_ok(
      act(world, "turns another off", &Plugins.switch(person(&1), @key, false, site_id(&1)))
    )
  end

  test "one that says it stays on cannot be turned off, by anybody" do
    world = :plain |> store_of(Ground) |> person(:keeper, @keeper)

    assert_refused(
      act(
        world,
        "turns it off",
        &Plugins.switch(person(&1), "test_shop.ground", false, site_id(&1))
      ),
      "It stays on: another part of the shop stands on it."
    )

    assert Plugins.on?(Ground, site_id(world))
    assert %{always_on: true} = row(world, "test_shop.ground")
  end

  defp store_of(name, plugin), do: world() |> store(name) |> plug_in(plugin)

  test "its runs, their time and what failed are counted for its own store, by the name of the error alone" do
    world = shop()
    other = shop(:other)
    site_id = site_id(world)
    assert {:ok, _asked} = PluginRun.ask(Events.order_before_place(), %{order: :fine}, site_id)

    assert {:refuse, _why} =
             PluginRun.ask(Events.order_before_place(), %{order: :broken}, site_id)

    PluginRun.tell(Events.order_paid(), %{order: :broken}, site_id)
    listen(world)
    assert Failure.guarded(TestLoyalty.Points, :heard, [%{order: :broken}, site_id]) == :error
    Runs.flush(site_id)
    Runs.flush(site_id)

    assert %{runs: 4, failed: 3, failures: failures} = health = row(world).health
    assert health.took_ms > 0
    assert health.checkout_ms > 0
    assert Health.failing?(health)
    assert List.last(health.days).runs == 4
    assert Enum.all?(failures, &(&1.failure == "ArgumentError"))
    refute inspect(health) =~ "pat@example.com"
    assert %{runs: 0} = row(other).health
  end

  test "Commerce's own pieces are none of the list" do
    ids = for %{id: id} <- MishkaCommerce.plugins!(as(shop())), do: id
    refute "card" in ids
    refute "app:mishka_commerce" in ids
    assert Installed.own?("card")
  end

  test "a store fills in the settings its plugin named, and the plugin reads them" do
    world = shop()

    assert %{rate: 5, welcome: true, api_token: nil} =
             Plugins.settings(TestLoyalty.Points, site_id(world))

    values = %{"rate" => 9, "welcome" => false, "api_token" => Secret.new("tell-nobody")}

    world =
      act(
        world,
        "saves",
        &MishkaCommerce.keep_plugin_settings(%{plugin: @key, values: values}, as(&1)),
        keep: :kept
      )

    assert_ok(world)

    assert %{rate: 9, welcome: false, api_token: "tell-nobody"} =
             Plugins.settings(TestLoyalty.Step, site_id(world))

    kept = thing(world, :kept)

    assert_ok(
      act(
        world,
        "changes",
        &MishkaCommerce.change_plugin_settings(kept, %{values: %{"rate" => 3}}, as(&1))
      )
    )

    assert %{rate: 3, api_token: "tell-nobody"} = Plugins.settings(@key, site_id(world))

    refute inspect(MishkaCommerce.plugin_settings!(@key, as(world)), limit: :infinity) =~
             "tell-nobody"

    told = Ash.read!(MishkaCommerce.EventLog, tenant: site_id(world), authorize?: false)
    refute inspect(told, limit: :infinity, printable_limit: :infinity) =~ "tell-nobody"
    assert_in_words(MishkaCommerce.Extend.PluginSettings)
    assert %{rate: 5} = Plugins.settings(@key, site_id(shop(:other)))
  end

  test "what does not fit the struct is refused, whoever sends it" do
    world = shop()

    for values <- [%{"rate" => 99}, %{"rate" => "x"}, %{"more" => 1}] do
      saves = &MishkaCommerce.keep_plugin_settings(%{plugin: @key, values: values}, as(&1))
      assert_refused(act(world, "saves", saves), "A setting needs another look.")
    end

    none = &MishkaCommerce.keep_plugin_settings(%{plugin: "test_shop.none", values: %{}}, as(&1))
    assert_refused(act(world, "saves", none), "This plugin has no settings.")
    packer = person(world, :packer)
    saves = &MishkaCommerce.keep_plugin_settings(%{plugin: @key, values: %{}}, as(&1))
    assert_forbidden(act(packer, "saves", saves))
  end

  test "every name of Commerce has words, and says whether it is used" do
    for name <- Points.all() do
      assert Points.sort(name), name
      assert Points.words(name) != name, name
      assert Points.may(name) != ""
    end
  end
end
