# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.WorldTest do
  use MishkaCommerce.Test.Case, async: true

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.{Events, PluginRun, Settings}

  @question Events.cart_before_add()
  @notice Events.order_paid()

  defp rename(world, name) do
    details = %{legal_name: name, address: "14 Clay Street"}
    MishkaCommerce.update_store_profile(profile(world), details, as(world))
  end

  defp add(world), do: PluginRun.ask(@question, %{quantity: 1}, site_id(world))
  defp pay(world), do: PluginRun.tell(@notice, %{order: 7}, site_id(world))

  test "a pipe over stores and people reads as what happened" do
    world =
      world()
      |> store(:kiln)
      |> person(:packer)
      |> act("renames the store", &rename(&1, "Clay Ltd"))
      |> assert_forbidden()
      |> person(:owner)
      |> act("renames the store", &rename(&1, "Clay Ltd"), keep: :renamed)
      |> assert_ok()
      |> assert_announced("store", :changed)

    assert thing(world, :renamed).legal_name == "Clay Ltd"

    assert story(world) == """
           kiln: packer renames the store -> refused: forbidden
           kiln: owner renames the store -> done
             announced store changed\
           """
  end

  test "a sample store has its currency and languages, any other what it is given" do
    world = world() |> store(:dar) |> store(:tea, currency: "JPY", languages: ["ja", "en"])

    assert %{currency: "JPY", state: :open} = profile(world)
    assert Languages.site(site_id(world)) == ["ja", "en"]

    back = store(world, :dar)
    assert %{currency: "AED", order_prefix: "DB", time_zone: "Asia/Dubai"} = profile(back)
    assert Languages.site(site_id(back)) == ["ar", "en"]
  end

  test "each person belongs to their store, and is the same one after" do
    kiln = world() |> store(:kiln) |> person(:packer)
    dar = kiln |> store(:dar) |> person(:packer)
    clerk = person(dar, :clerk, ["admin:dashboard:commerce:order"])

    assert person(store(dar, :dar)) == nil
    assert person(clerk |> store(:kiln) |> person(:packer)) == person(kiln)
    assert person(dar).site_id == site_id(dar)
    assert Enum.map(person(clerk).permissions, & &1.name) == ["admin:dashboard:commerce:order"]
    assert %{site_id: nil} = clerk |> person(:master) |> person()
  end

  test "a world with no store says what to do" do
    assert_raise ArgumentError, ~r/store\/2/, fn -> site_id(world()) end
  end

  test "a plugin of one store refuses, with its sentence or by failing, and no other's does" do
    world()
    |> store(:other)
    |> store(:shop)
    |> answer(@question, fn _payload -> {:refuse, "Not on a Sunday."} end)
    |> act("adds a cup", &add/1)
    |> assert_refused("Sunday")
    |> store(:other)
    |> act("adds a cup", &add/1)
    |> assert_ok()
    |> store(:shop)
    |> answer(@question, &{:ok, %{&1 | quantity: 2}})
    |> act("adds a cup", &add/1)
    |> assert_ok()
  end

  test "a notice is heard with its payload, by the store it is of" do
    world()
    |> store(:other)
    |> store(:shop)
    |> hear(@notice)
    |> act("pays", &pay/1)
    |> assert_told(@notice, &assert(&1.order == 7))
    |> store(:other)
    |> refute_told(@notice)
    |> act("looks", fn _world -> :ok end)
    |> store(:shop)
    |> refute_told(@notice)
  end

  test "a thing is kept by its name and read again" do
    world =
      world()
      |> store(:shop)
      |> thing(:profile, &profile/1)
      |> person(:owner)
      |> act("renames the store", &rename(&1, "Clay Ltd"))

    assert thing(world, :profile).legal_name == "The Test Shop Ltd"
    assert world |> refresh(:profile) |> thing(:profile) |> Map.fetch!(:legal_name) == "Clay Ltd"
  end

  test "a store's setting is its own, and one no area defines is a mistake" do
    world =
      world() |> store(:other) |> store(:shop) |> setting("commerce.plugin.test.word", "late")

    assert Settings.get("commerce.plugin.test.word", site_id(world)) == "late"
    refute Settings.get("commerce.plugin.test.word", site_id(store(world, :other)))
    assert_raise ArgumentError, ~r/no area/, fn -> setting(world, "commerce.test.word", 9) end
  end

  test "a store with a person is made with few queries" do
    assert {%{}, made} =
             MishkaCommerce.Test.queries(fn -> world() |> store(:shop) |> person(:packer) end)

    assert made <= 40
  end
end
