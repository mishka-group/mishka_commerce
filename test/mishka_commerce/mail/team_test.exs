# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.TeamTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Sales

  require Ash.Query

  alias MishkaCmsCore.Notify.Notification
  alias MishkaCommerce.Mail.Hooks.Team

  @orders ["admin:dashboard:commerce:order"]

  defp told(world) do
    Notification
    |> Ash.Query.filter(type in ["commerce:order:placed", "commerce:stock:ran_low"])
    |> Ash.read!(tenant: site_id(world), authorize?: false)
  end

  defp kiln, do: world() |> store(:kiln) |> person(:packer, @orders) |> person(:owner)

  test "a new order is told to the people who may see orders, with no word of the buyer" do
    world = sold(kiln(), :mug, email: "mara@example.com")
    Team.order(thing(world, :mug).id, site_id(world))

    assert [_ | _] = told = told(world)
    assert Enum.all?(told, &(&1.body == thing(world, :mug).number))
    refute inspect(told) =~ "mara@example.com"
  end

  test "a store that switched the notice off is told nothing, and neither is one of a test order" do
    world = kiln() |> setting("commerce.notices.order", false) |> sold(:mug)
    Team.order(thing(world, :mug).id, site_id(world))
    assert told(world) == []

    world = setting(world, "commerce.notices.order", true)
    Ash.Seed.update!(now(world, :mug), %{test: true})
    Team.order(thing(world, :mug).id, site_id(world))
    assert told(world) == []
  end
end
