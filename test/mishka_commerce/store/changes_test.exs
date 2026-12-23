# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.ChangesTest do
  # Not async: a setting is read back by a process of the node.
  use MishkaCommerce.Test.Case, async: false

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCommerce.Orders.FlowStep
  alias MishkaCommerce.Samples.GiftCard
  alias MishkaCommerce.Settings
  alias MishkaCommerce.Store.Helpers.{Changes, ChangeWords, Team}
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.Assertions

  defp last(world, viewer), do: world |> site_id() |> Changes.last(viewer, 6)

  test "what somebody changed is one sentence with their name, the last first" do
    world = world() |> store(:kiln) |> person(:owner)
    MishkaCommerce.show_currency!(%{code: "EUR", rate: "0.92"}, as(world))
    MishkaCommerce.renumber_store!(profile(world), %{order_prefix: "ZZ"}, as(world))
    {:ok, false} = put(world, "commerce.languages.round_shown", false)
    {:ok, ["es"]} = put(world, "commerce.languages.hidden", ["es"])
    {:ok, []} = put(world, "commerce.languages.hidden", [])

    assert [
             %{text: shown},
             %{text: hidden, by: by, area: "Languages and currencies"},
             %{text: round},
             %{text: "Order prefix set to " <> _, area: "Settings"},
             %{text: euro} | _older
           ] = last(world, Test.actor(store(world), :master))

    assert unmarked(hidden) == "Spanish is no longer shown in the shop"
    assert unmarked(shown) == "Spanish is shown in the shop again"
    assert unmarked(round) =~ "off"
    assert unmarked(euro) =~ "EUR"
    assert by in [person(world).name, to_string(person(world).email)]
  end

  test "a master's change is told to the store's owner without the master's email" do
    world = world() |> store(:kiln) |> person(:owner)
    master = Test.actor(store(world), :master)
    as_master = [tenant: site_id(world), actor: AdminSite.acting(master, site_id(world))]
    MishkaCommerce.show_currency!(%{code: "EUR", rate: "0.92"}, as_master)

    assert [%{by: :platform} | _older] = last(world, person(world))
    assert [%{by: email} | _older] = last(world, master)
    assert email == to_string(master.email)
  end

  test "a currency is named in each of its lines, after it is gone too" do
    world = world() |> store(:kiln) |> person(:owner)
    euro = MishkaCommerce.show_currency!(%{code: "EUR", rate: "0.92"}, as(world))
    euro = MishkaCommerce.set_currency_rate!(euro, %{rate: "0.9500"}, as(world))
    euro = MishkaCommerce.switch_currency!(euro, %{on: false}, as(world))
    MishkaCommerce.remove_currency!(euro, as(world))

    lines =
      for %{text: text} <- last(world, Test.actor(store(world), :master)), do: unmarked(text)

    assert [removed, off, rate, _added | _older] = lines
    for line <- [removed, off, rate], do: assert(line =~ "EUR")
    assert rate =~ ~r/0\.95$/
  end

  test "no line that is written speaks of a thing without its name, or says only that it changed" do
    world =
      world() |> store(:kiln) |> person(:owner) |> MishkaCommerce.Test.Catalogue.live(:mug)

    MishkaCommerce.hide_product!(thing(world, :mug), %{}, as(world))
    {:ok, 30} = put(world, "commerce.stock.hold_minutes", 30)

    assert [%{text: hold, area: "Stock"}, %{text: hidden, area: "Products"} | _older] =
             last(world, Test.actor(store(world), :master))

    assert unmarked(hidden) =~ "Mug"
    assert unmarked(hidden) =~ "hidden"
    assert unmarked(hold) =~ "30"
  end

  test "every resource says each of its changes in a sentence" do
    written =
      for resource <- Ash.Domain.Info.resources(MishkaCommerce),
          AshEvents.Events in Spark.extensions(resource),
          do: Assertions.assert_in_words(resource)

    assert FlowStep in written
  end

  test "a step, a way to pay and a collection are told by their names" do
    world = world() |> store(:kiln) |> person(:owner)
    step = %{name: "Gift wrapping", who: "packing", target_hours: 4, after: "paid"}
    step = MishkaCommerce.add_flow_step!(step, as(world))
    MishkaCommerce.update_flow_step!(step, %{name: "Wrapping"}, as(world))
    assert [%{text: changed, area: "Order flow"} | _older] = last(world, person(world))
    assert unmarked(changed) == "The step Wrapping of an order was changed"
  end

  test "a plugin's resource says its own, and one with nothing to say is found" do
    event = %{resource: GiftCard, action: :create, data: %{"name" => "Ana"}}
    assert ChangeWords.text(event, nil) == "A gift card for Ana was made"
    assert ChangeWords.area(event) == "Gift cards"
    assert ChangeWords.missing(GiftCard) == [:update]
  end

  test "a product's change is told, and not each of its parts" do
    world = world() |> store(:kiln) |> person(:owner) |> MishkaCommerce.Test.Catalogue.draft(:mug)
    changes = last(world, Test.actor(store(world), :master))
    assert Enum.any?(changes, &(unmarked(&1.text) =~ "Mug"))
    refute Enum.any?(changes, &(&1.text =~ "Variant"))
  end

  test "a store's rows are its own, and only what the reader may see" do
    world = world() |> store(:kiln) |> person(:owner)
    MishkaCommerce.show_currency!(%{code: "EUR", rate: "0.92"}, as(world))
    elsewhere = world |> store(:matcha)

    refute Enum.any?(
             last(elsewhere, Test.actor(store(elsewhere), :master)),
             &(unmarked(&1.text) =~ "EUR")
           )

    assert last(world, Test.actor(store(world), :nobody)) == []
  end

  test "each person counts once, in the first set they hold whole" do
    world = store(world(), :kiln)
    for role <- [:owner, :packer, :packer, :support], do: Test.actor(store(world), role)
    Test.actor(store(world), ["admin:dashboard:commerce:discount"])
    Test.actor(store(world), ["admin:dashboard:runtime:page"])

    assert %{owner: 1, packer: 2, support: 1, shop_manager: 0, bookkeeper: 0, others: 1} =
             world |> site_id() |> Team.counts()
  end

  defp put(world, key, value), do: Settings.put(person(world), key, value, site_id(world))
  defp unmarked(text), do: MishkaCmsCore.Test.Text.unmarked(text)
end
