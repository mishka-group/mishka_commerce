# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.ListsTest do
  @moduledoc "The other lists as a file: each comes back as it went out, goes into another store, and shows what the person may see."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Buyers, Catalogue, Custom, Io, Offers, Parcels, Sales, Stock}

  alias MishkaCommerce.Io.Lists

  @customers ["admin:dashboard:commerce:customer"]

  setup do
    %{world: world() |> store(:kiln) |> person(:owner)}
  end

  defp file(heads, rows), do: Enum.join([heads | rows], "\r\n") <> "\r\n"

  defp bare(csv, columns), do: csv |> rows() |> Enum.map(&Map.drop(&1, columns)) |> Enum.sort()

  test "every list goes out, and one brought back unchanged writes nothing", %{world: world} do
    world =
      world
      |> field(:clay)
      |> live(:mug)
      |> stocked(:mug, 3)
      |> collection(:gifts, products: [:mug])
      |> customer(:mara, address: %{}, tags: ["Cafe"])
      |> discount(:spring)
      |> bought(:first, mug: 1)
      |> packs(:parcel, :first)

    add_rule(world)

    for list <- Lists.keys() do
      csv = exported(world, list)
      assert [_row | _more] = rows(csv), list

      if list |> Lists.fetch!() |> Lists.imports?() do
        run = imported(world, list, csv)
        assert problems(run, world) == [], list
        assert %{added: 0, updated: 0, wrong: 0, same: same} = run
        assert same > 0, list
      end
    end
  end

  test "stock is counted by the SKU, and a SKU the store does not have is named", %{world: world} do
    world = world |> live(:mug) |> stocked(:mug, 3)
    sku = variant(world, :mug).sku

    run =
      imported(world, "stock", file("sku,on_shelf", ["#{sku},12", "NONE-1,4"]), find_by: "sku")

    assert %{updated: 1, wrong: 1} = run
    assert [{3, "sku", _words}] = problems(run, world)
    assert_stock(world, :mug, on_shelf: 12)
  end

  test "customers come in with their address, tags and yes, and are found by their email", %{
    world: world
  } do
    heads = "name,email,tags,agreed,line1,city,region,postcode,country"
    mara = "Mara Voss,mara@example.com,Cafe | Trade,yes,1 Quay,Portland,OR,97214,US"

    assert %{added: 1, wrong: 0} = run = imported(world, "customers", file(heads, [mara]))
    assert problems(run, world) == []
    assert [row] = world |> exported("customers") |> rows()

    assert %{"tags" => "Cafe | Trade", "agreed" => "yes", "city" => "Portland"} = row

    moved = String.replace(mara, "1 Quay", "2 Quay")

    assert %{updated: 1, added: 0} =
             imported(world, "customers", file(heads, [moved]), find_by: "email")

    assert [%{"line1" => "2 Quay"}] = world |> exported("customers") |> rows()
  end

  test "a customer nobody can write to is named by its line", %{world: world} do
    run =
      imported(world, "customers", file("name,email", ["Mara,mara@example.com", "Rob,no-mail"]))

    assert %{added: 1, wrong: 1} = run
    assert [{3, "email", _words}] = problems(run, world)
  end

  test "a field of the store is a column by its key, for who keeps the list", %{world: world} do
    world =
      world
      |> field(:shoe, record: :customer, places: [:editor])
      |> customer(:mara, name: "Mara Voss")
      |> fills(:mara, %{"custom.shoe" => "Size 40"})
      |> person(:clerk, @customers)

    csv = exported(world, "customers", columns: ["id", "custom.shoe"])
    assert [%{"custom.shoe" => "Size 40"}] = rows(csv)

    assert %{updated: 1, wrong: 0} =
             imported(world, "customers", String.replace(csv, "Size 40", "Size 41"))

    assert custom(world, :mara, :customer)["custom.shoe"] == "Size 41"
  end

  test "discounts go into another store with the products and collections they are for", %{
    world: world
  } do
    world = live(world, :mug, variants: [%{price: "28.00", sku: "MUG-1"}])
    ids = [thing(world, :mug).id]
    world = discount(world, :spring, code: "SPRING", percent: 15, product_ids: ids)
    discounts = exported(world, "discounts")
    products = exported(world, "products", columns: ~w(name sku price))

    mill = world |> store(:mill) |> person(:owner)
    assert %{wrong: 1} = run = imported(mill, "discounts", discounts, try: true)
    assert [{2, "products", _bring_it_first}] = problems(run, mill)

    assert %{added: 1} = imported(mill, "products", products)
    run = imported(mill, "discounts", discounts)
    assert {problems(run, mill), run.added} == {[], 1}
    assert bare(exported(mill, "discounts"), ["id"]) == bare(discounts, ["id"])
  end

  test "fields and rules make the same settings in another store", %{world: world} do
    world = field(world, :clay, kind: "choice", choices: ["Oat", "Moss"])
    add_rule(world)
    fields = exported(world, "fields")
    rules = exported(world, "rules")

    mill = world |> store(:mill) |> person(:owner)

    for {list, csv} <- [{"fields", fields}, {"rules", rules}] do
      assert %{added: 1, wrong: 0} = run = imported(mill, list, csv)
      assert problems(run, mill) == []
      assert bare(exported(mill, list), ["id"]) == bare(csv, ["id"])
    end
  end

  test "orders are only taken out, with what was bought and paid", %{world: world} do
    world = sold(world, :first)
    assert [%{"number" => _number, "things" => things}] = world |> exported("orders") |> rows()
    assert things =~ " x "

    asked = %{task: :import, list: "orders", path: "/nowhere", file_name: "orders.csv"}
    assert {:error, _only_out} = MishkaCommerce.start_run(asked, as(world))
  end

  defp add_rule(world) do
    MishkaCommerce.add_rule!(
      %{
        name: "Tell us",
        event: "order.paid",
        steps: [%{"field" => "hold"}]
      },
      as(world)
    )
  end
end
