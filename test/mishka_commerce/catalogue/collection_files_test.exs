# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0
defmodule MishkaCommerce.Catalogue.CollectionFilesTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Catalogue.{CollectionFile, CollectionsFile}

  defp lines(%{body: body}) do
    assert Localized.unmark(body) == body
    body |> String.trim_leading("\uFEFF") |> String.split("\r\n", trim: true)
  end

  setup do
    world =
      world()
      |> store(:atelier, currency: "HUF")
      |> person(:owner)
      |> live(:mug, price: 125_050)
      |> collection(:all, rules: [{"price", "over", 1}])

    %{world: world}
  end

  test "a price is a number and a currency, for a spreadsheet to add up", %{world: world} do
    {:ok, file} = CollectionFile.file(%{row: thing(world, :all)})
    assert [heads, mug] = lines(file)
    assert heads =~ "Price from,Price to,Currency"
    assert mug =~ ",1250.50,1250.50,HUF,"
  end

  test "the rules are words with no marks of a page", %{world: world} do
    {:ok, file} = CollectionsFile.file(%{row: person(world)})
    assert [_heads, all] = lines(file)
    assert all =~ thing(world, :all).name
  end
end
