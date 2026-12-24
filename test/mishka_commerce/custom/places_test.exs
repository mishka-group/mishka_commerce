# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.PlacesTest do
  @moduledoc "Where a custom field shows: the shop and its filters, the list of products, and the file of an export."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Catalogue, Custom, Io, Storefront}

  alias MishkaCommerce.Catalogue.{Product, ProductList}
  alias MishkaCommerce.Io.Lists
  alias MishkaCommerce.Io.Maps.Products
  alias MishkaCommerce.Storefront.{Filters, Kept, Listing}

  @shop [:editor, :shop, :filter]

  setup do
    world =
      world()
      |> store(:kiln)
      |> person(:owner)
      |> field(:glaze, kind: "choice", choices: ["Oat", "Moss"], places: @shop)
      |> field(:care, places: [:editor])
      |> field(:batch, record: :variant, kind: "number", places: [:editor, :shop])
      |> live(:mug)
      |> live(:bowl)
      |> fills(:mug, %{"custom.glaze" => "Oat", "custom.care" => "Wash by hand"})
      |> fills(:bowl, %{"custom.glaze" => "Moss"})

    %{world: world, visitor: visitor(world)}
  end

  defp names(%{items: items}), do: Enum.map(items, & &1.name)

  test "a visitor reads what the store put on the shop and nothing else", %{world: world} do
    [shown] =
      thing(world, :mug).id
      |> MishkaCommerce.public_product!(tenant: site_id(world), load: [:shop_fields])
      |> Map.fetch!(:shop_fields)

    assert %{key: "custom.glaze", name: "Glaze", said: "Oat"} = shown
  end

  test "a list of the shop has the filter, and an address finds with it", context do
    %{world: world, visitor: visitor} = context
    assert "option:custom.glaze" in Filters.offered(site_id(world))
    assert %{label: "Glaze", values: values} = List.last(Filters.of(visitor))
    assert Enum.map(values, & &1.value) == ["Oat", "Moss"]

    listing = Listing.read(visitor, %{"option" => %{"custom.glaze" => ["Oat"]}})
    assert ["Mug" <> _number] = names(listing)
    assert listing.asked.narrowed?
  end

  test "a field that is not on the filters is not read from an address", %{visitor: visitor} do
    asked = %{"option" => %{"custom.care" => ["Wash by hand"]}}
    listing = Listing.read(visitor, asked)
    refute listing.asked.narrowed?
    assert listing.count == 2
  end

  test "the list of products narrows by a choice", %{world: world} do
    found = fn pick ->
      Product
      |> ProductList.narrow(:field, pick, site_id(world))
      |> Ash.read!(as(world))
      |> Enum.map(& &1.id)
    end

    assert found.("custom.glaze=Moss") == [thing(world, :bowl).id]
    assert found.("custom.care=Wash by hand") == []
    assert length(found.("nonsense")) == 2
  end

  test "an export has a column for each field, under its key", %{world: world} do
    csv = exported(world, "products", columns: ["name", "custom.glaze", "custom.care"])
    assert csv =~ ~r/^Mug \d+,Oat,Wash by hand\r$/m
    assert {"Glaze", "custom.glaze"} in Lists.columns(Products, site_id(world))
  end

  test "each of the filter, the shop and the export forgets a field that is put away", context do
    %{world: world, visitor: visitor} = context
    MishkaCommerce.archive_field!(thing(world, :glaze), as(world))
    :sys.get_state(Kept)
    listing = Listing.read(visitor, %{"option" => %{"custom.glaze" => ["Oat"]}})
    assert Filters.of(visitor) == []
    assert listing.count == 2
    refute {"Glaze", "custom.glaze"} in Lists.columns(Products, site_id(world))
  end
end
