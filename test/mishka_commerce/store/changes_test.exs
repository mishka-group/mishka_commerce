# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.ChangesTest do
  # Not async: a setting is read back by a process of the node.
  use MishkaCommerce.Test.Case, async: false

  alias MishkaCommerce.Settings
  alias MishkaCommerce.Store.Helpers.{Changes, Team}
  alias MishkaCommerce.Test

  defp last(world, viewer), do: world |> site_id() |> Changes.last(viewer, 6)

  test "what somebody changed is one sentence with their name, the last first" do
    world = world() |> store(:kiln) |> person(:owner)
    MishkaCommerce.show_currency!(%{code: "EUR", rate: "0.92"}, as(world))
    MishkaCommerce.renumber_store!(profile(world), %{order_prefix: "ZZ"}, as(world))
    {:ok, false} = put(world, "commerce.languages.round_shown", false)
    {:ok, ["es"]} = put(world, "commerce.languages.hidden", ["es"])

    assert [
             %{text: hidden, by: by},
             %{text: round},
             %{text: "Order prefix set to " <> _},
             %{text: euro} | _older
           ] = last(world, Test.actor(store(world), :master))

    assert unmarked(round) == "Round the shown prices: off"
    assert unmarked(hidden) == "Languages the shop does not show: changed"
    assert unmarked(euro) == "EUR added as a shown currency"
    assert by in [person(world).name, to_string(person(world).email)]
  end

  test "a product's change is told, and not each of its parts" do
    world = world() |> store(:kiln) |> person(:owner) |> MishkaCommerce.Test.Catalogue.draft(:mug)
    changes = last(world, Test.actor(store(world), :master))
    assert Enum.any?(changes, &(unmarked(&1.text) == "Product created"))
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
