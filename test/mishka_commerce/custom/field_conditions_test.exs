# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.FieldConditionsTest do
  @moduledoc "What a collection and a segment ask of the custom fields of a store."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Buyers, Catalogue, Custom}
  require Ash.Query

  alias MishkaCommerce.Buyers.{SegmentFields, Segments}
  alias MishkaCommerce.Catalogue.{CollectionFields, Product}
  alias MishkaCommerce.Conditions

  @asked [:editor, :filter]

  setup do
    world = world() |> store(:kiln) |> person(:owner) |> live(:mug) |> live(:bowl)
    %{world: world}
  end

  defp has(key, op, value \\ nil), do: %{"field" => key, "op" => op, "value" => value}

  defp fitting(world, condition) do
    site_id = site_id(world)
    assert Conditions.problem([condition], CollectionFields.all(site_id)) == nil

    ids =
      Product
      |> Ash.Query.filter(^CollectionFields.holds(condition, site_id))
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Enum.map(& &1.id)

    for name <- [:mug, :bowl], thing(world, name).id in ids, do: name
  end

  defp day(days), do: Date.utc_today() |> Date.add(days) |> Date.to_iso8601()

  for {kind, value, asked} <- [
        {"text", "Warm Water",
         [{"has", "water", [:mug]}, {"is", "warm water", [:mug]}, {"has", "%", []}]},
        {"number", "12.5",
         [{"over", "12", [:mug]}, {"under", "12.5", []}, {"under", 13, [:mug]}]},
        {"yes_no", true, [{"is", "yes", [:mug]}, {"is", "no", [:bowl]}]},
        {"link", "https://example.com", [{"filled", nil, [:mug]}]}
      ] do
    test "a #{kind} is asked as such", %{world: world} do
      world =
        world
        |> field(:one, kind: unquote(kind), places: @asked)
        |> fills(:mug, %{"custom.one" => unquote(value)})
        |> assert_ok()

      for {op, value, names} <- unquote(Macro.escape(asked)),
          do: assert(fitting(world, has("custom.one", op, value)) == names)
    end
  end

  test "a day is asked from today, and an amount in the money of the store", %{world: world} do
    world =
      world
      |> field(:fired, kind: "date", places: @asked)
      |> field(:deposit, kind: "amount", places: @asked)
      |> fills(:mug, %{"custom.fired" => day(-10), "custom.deposit" => "40"})
      |> fills(:bowl, %{"custom.fired" => day(5)})

    assert fitting(world, has("custom.fired", "last", 30)) == [:mug]
    assert fitting(world, has("custom.fired", "before", 9)) == [:mug]
    assert fitting(world, has("custom.fired", "next", 7)) == [:bowl]
    over = has("custom.deposit", "over", %{"amount" => "39.99", "currency" => "USD"})
    assert fitting(world, over) == [:mug]
  end

  test "a choice is one or is not one, and of a variant when one of them fits", %{world: world} do
    world =
      world
      |> field(:glaze, kind: "choice", choices: ["Oat", "Moss"], places: @asked)
      |> field(:batch, record: :variant, places: @asked)
      |> fills(:mug, %{"custom.glaze" => "Oat"})
      |> then(&thing(&1, :small, variant(&1, :bowl)))
      |> fills(:small, %{"custom.batch" => "B-1"})

    assert fitting(world, has("custom.glaze", "is", "Oat")) == [:mug]
    assert fitting(world, has("custom.glaze", "not", "Oat")) == [:bowl]
    assert fitting(world, has("custom.batch", "is", "b-1")) == [:bowl]
  end

  test "is there only for a field on the filters, and one put away fits nothing", %{world: world} do
    world = world |> field(:care) |> field(:glaze, places: @asked)
    world = fills(world, :mug, %{"custom.glaze" => "Oat"})
    keys = &for(%{key: "custom." <> _ = key} <- CollectionFields.all(site_id(&1)), do: key)
    assert keys.(world) == ["custom.glaze"]

    MishkaCommerce.archive_field!(thing(world, :glaze), as(world))
    assert keys.(world) == []
    expression = CollectionFields.holds(has("custom.glaze", "is", "Oat"), site_id(world))
    query = Ash.Query.filter(Product, ^expression)
    assert Ash.count!(query, tenant: site_id(world), authorize?: false) == 0
  end

  test "a segment asks its customers, for who may see customers alone", %{world: world} do
    world =
      world
      |> field(:trade, record: :customer, kind: "yes_no", places: @asked)
      |> customer(:mara)
      |> customer(:ada)
      |> fills(:mara, %{"custom.trade" => true})

    assert Enum.any?(SegmentFields.all(site_id(world)), &(&1.key == "custom.trade"))
    condition = has("custom.trade", "is", "yes")
    assert %{now: 1} = Segments.count([condition], site_id(world))

    reader = person(world, :reader, ["admin:dashboard:commerce:customer"])

    assert [_mara] =
             MishkaCommerce.Buyers.Customer
             |> Ash.Query.filter(^SegmentFields.holds(condition, site_id(world)))
             |> Ash.read!(as(reader))
  end
end
