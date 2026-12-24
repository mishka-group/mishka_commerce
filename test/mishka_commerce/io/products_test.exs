# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.ProductsTest do
  @moduledoc "The products as a file: a seller changes prices in a spreadsheet, and each row that is wrong is named."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Catalogue, Io}

  alias MishkaCommerce.Catalogue.Product

  setup do
    %{world: world() |> store(:kiln) |> person(:owner)}
  end

  defp said(world, facts), do: [Map.merge(words(world, :mug), Map.new(facts))]

  defp product(world, name), do: thing(world, name) |> then(&read!(world, &1.id))

  defp read!(world, id),
    do: Ash.get!(Product, id, [load: [:variants, :texts, options: [:name, :values]]] ++ as(world))

  test "a seller takes the shown rows out, changes a price and brings them back", %{world: world} do
    world = world |> live(:mug, price: 2800) |> live(:vase, price: 6400) |> draft(:bowl)

    csv =
      exported(world, "products", filters: %{"state" => "live"}, columns: ~w(id name sku price))

    assert length(rows(csv)) == 2
    refute csv =~ variant(world, :bowl).sku

    run = imported(world, "products", String.replace(csv, "28.00", "30.50"))
    assert %{read: 2, updated: 1, same: 1, added: 0, wrong: 0} = run
    assert Money.equal?(variant(world, :mug).price, Money.new(:USD, "30.50"))
    assert Money.equal?(variant(world, :vase).price, Money.new(:USD, "64.00"))
  end

  test "the ticked rows alone", %{world: world} do
    world = world |> live(:mug) |> live(:vase)
    assert [%{"id" => id}] = world |> exported("products", ids: [thing(world, :mug).id]) |> rows()
    assert id == thing(world, :mug).id
  end

  test "a name that starts like a formula is harmless in the file and comes back as it was", %{
    world: world
  } do
    world = live(world, :mug, texts: said(world, name: "=SUM(A1:A9)"))
    csv = exported(world, "products", columns: ["id", "name", "price"])
    assert csv =~ "'=SUM(A1:A9)"
    refute csv =~ ~r/(^|,)=SUM/m
    assert %{same: 1, updated: 0} = imported(world, "products", csv)
    assert %{texts: [%{name: "=SUM(A1:A9)"}]} = product(world, :mug)
  end

  test "a column that is not there is left alone, and an empty cell clears", %{world: world} do
    world =
      live(world, :mug, price: 2800, texts: said(world, tagline: "Holds 300 ml"), type: "Mugs")

    id = thing(world, :mug).id
    assert %{updated: 1, wrong: 0} = imported(world, "products", "id,tagline\r\n#{id},\r\n")
    assert %{type: "Mugs", texts: [%{tagline: nil}]} = product(world, :mug)
  end

  test "each row that is wrong is named by its line, and the others go in", %{world: world} do
    world = live(world, :mug, variants: [%{price: "28.00", sku: "MUG-1"}])

    text =
      Enum.join(
        [
          "name,price,sku,status",
          "Vase,64.00,VASE-1,draft",
          "Bowl,abc,BOWL-1,draft",
          "Cup,5.00,CUP-1,sold",
          ",5.00,NO-1,draft"
        ],
        "\r\n"
      )

    run = imported(world, "products", text)

    assert [{3, "price", price}, {4, "status", status}, {5, "name", _name}] = problems(run, world)
    assert %{added: 1, wrong: 3} = run
    assert price =~ "abc"
    assert status =~ "sold"
  end
end
