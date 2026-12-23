# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.OwnTileTest do
  # Not async: the logo of a site is a setting, read back by a process of the node.
  use MishkaCommerce.Test.Case, async: false

  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Catalogue.{Look, Looks}

  @box %{name: "Mailer", size: "20 x 10 x 2 cm", weight_grams: 40}

  setup do
    %{world: world() |> store(:kiln) |> person(:owner)}
  end

  defp look(record, world), do: Ash.load!(record, :look, as(world)).look

  test "a box and a zone nobody coloured have their usual icon on a colour of the palette", %{
    world: world
  } do
    palette = world |> site_id() |> Looks.palette()
    box = MishkaCommerce.create_box!(@box, as(world))
    zone = MishkaCommerce.create_shipping_zone!(%{name: "Home", countries: ["DE"]}, as(world))

    assert %Look{from: "palette", icon: "box", color: color} = look(box, world)
    assert %Look{from: "palette", icon: "globe"} = look(zone, world)
    assert color in palette
  end

  test "what the seller chose is drawn, and only a colour and an icon there are", %{world: world} do
    chosen = %{icon: "mail", color: "#343846"}
    box = MishkaCommerce.create_box!(Map.merge(@box, chosen), as(world))
    assert %Look{icon: "mail", color: "#343846", ink: "#ffffff"} = look(box, world)

    change = fn facts ->
      act(world, "changes the box", &MishkaCommerce.update_box(box, facts, as(&1)))
    end

    assert_refused(change.(%{icon: "no-such-icon"}), ~r/not an icon/)
    assert_refused(change.(%{color: "moss"}), ~r/is a colour/)
  end

  test "a store is drawn by its site's logo, until somebody chose a colour or an icon", %{
    world: world
  } do
    store = fn -> look(profile(world), world) end
    assert %Look{photo: nil, icon: "store"} = store.()

    {:ok, _logo} = Settings.put("site.logo", "/images/kiln.svg", site_id: site_id(world))
    assert %Look{photo: "/images/kiln.svg"} = store.()

    MishkaCommerce.update_store_profile!(profile(world), %{icon: "cup"}, as(world))
    assert %Look{photo: nil, icon: "cup"} = store.()
  end
end
