# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.RecordTypeTest do
  @moduledoc "A record of the shop's own kind that many products pick: a size chart, a designer."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Catalogue, Custom}

  alias MishkaCommerce.Custom.Fields

  setup do
    %{world: world() |> store(:kiln) |> person(:owner) |> record_type(:size_chart)}
  end

  defp does(world, name, what, fun),
    do: act(world, "#{what} #{name}", &fun.(thing(&1, name), as(&1)), keep: name)

  defp product_fields(world),
    do: for(f <- Fields.of(:product, site_id(world)), do: {f.name, f.key})

  test "gives each record that picks one a field of its own, and takes it along", %{world: world} do
    assert product_fields(world) == [{"Size chart", "custom.size_chart"}]
    assert %{fields: [%{"key" => "notes", "kind" => "text"}]} = thing(world, :size_chart)

    world =
      world
      |> does(
        :size_chart,
        "renames",
        &MishkaCommerce.update_record_type(&1, %{name: "Sizes"}, &2)
      )
      |> assert_ok()

    assert product_fields(world) == [{"Sizes", "custom.size_chart"}]

    world =
      world |> does(:size_chart, "archives", &MishkaCommerce.archive_record_type/2) |> assert_ok()

    assert product_fields(world) == []

    world =
      world |> does(:size_chart, "restores", &MishkaCommerce.restore_record_type/2) |> assert_ok()

    assert product_fields(world) == [{"Sizes", "custom.size_chart"}]
  end

  test "is picked on collections too, or no more, and what was picked is kept", %{world: world} do
    picked = fn world, on ->
      world
      |> does(
        :size_chart,
        "picks on",
        &MishkaCommerce.update_record_type(&1, %{picked_on: on}, &2)
      )
      |> assert_ok()
    end

    world = world |> live(:mug) |> type_record(:mugs, :size_chart)
    world = world |> fills(:mug, %{"custom.size_chart" => thing(world, :mugs).id}) |> assert_ok()
    world = picked.(world, [:collection])
    assert product_fields(world) == []
    assert [%{kind: "record"}] = Fields.of(:collection, site_id(world))
    world = picked.(world, [:product, :collection])
    assert [{"Size chart", "custom.size_chart"}] = product_fields(world)
    assert custom(world, :mug)["custom.size_chart"] == thing(world, :mugs).id
  end

  test "has records whose values are of the kind they say", %{world: world} do
    fields = [%{name: "Height", kind: "number"}, %{name: "Notes", kind: "text"}]
    world = record_type(world, :chart, name: "Chart", fields: fields)

    adds =
      &act(
        &1,
        "adds a record",
        fn world ->
          facts = %{type_id: thing(world, :chart).id, name: &2, values: &3}
          MishkaCommerce.add_type_record(facts, as(world))
        end,
        keep: :added
      )

    world = world |> adds.("Mugs", %{"height" => "9.50", "notes" => ""}) |> assert_ok()
    assert thing(world, :added).values == %{"height" => "9.5"}
    world |> adds.("Mugs", %{}) |> assert_refused("another record")
    world |> adds.("Bowls", %{"height" => "tall"}) |> assert_refused("needs a number")
    world |> adds.("Bowls", %{"width" => "1"}) |> assert_refused("no such field")
  end

  test "is refused with no field, two of a name, or a name that is taken", %{world: world} do
    adds =
      &act(&1, "adds", fn world -> MishkaCommerce.add_record_type(Map.new(&2), as(world)) end)

    text = %{name: "Notes", kind: "text"}
    world |> adds.(name: "Designer", fields: []) |> assert_refused("at least one")

    world
    |> adds.(name: "Designer", fields: [text, text])
    |> assert_refused("two fields of one name")

    world |> adds.(name: "Designer", fields: [%{text | kind: "choice"}]) |> assert_refused()
    world |> adds.(name: "size CHART", fields: [text]) |> assert_refused("another")

    world
    |> person(:seller, ["admin:dashboard:commerce:catalogue"])
    |> adds.(name: "A", fields: [text])
    |> assert_forbidden()
  end

  test "is named on a product by its record, in the shop too, and away with it", %{world: world} do
    world = world |> live(:mug) |> type_record(:mugs, :size_chart)
    world = world |> fills(:mug, %{"custom.size_chart" => thing(world, :mugs).id}) |> assert_ok()
    product = %{id: id} = %{id: thing(world, :mug).id, custom: custom(world, :mug)}
    shown = fn -> Fields.shown([product], :product, :editor, site_id(world), "en")[id] end
    assert [%{said: "Mugs"}] = shown.()
    world |> does(:mugs, "archives", &MishkaCommerce.archive_type_record/2) |> assert_ok()
    assert shown.() == []

    world
    |> fills(:mug, %{"custom.size_chart" => Ash.UUID.generate()})
    |> assert_refused("not a record")
  end
end
