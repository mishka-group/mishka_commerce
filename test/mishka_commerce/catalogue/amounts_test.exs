# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.AmountsTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue

  require Ash.Query

  alias Ecto.Adapters.SQL
  alias MishkaCommerce.{Amount, Repo}

  alias MishkaCommerce.Catalogue.{
    CollectionRow,
    Collections,
    Product,
    ProductExport,
    SetPrice,
    Variant
  }

  # As text and as structs these stand in another order than by their worth.
  @misleading ["9.00", "10.00", "100.00", "0.99", "1000.00"]

  defp shop, do: world() |> store(:kiln) |> person(:owner)

  defp reprice(world, name, facts),
    do: MishkaCommerce.reprice_variant(variant(world, name), facts, as(world))

  defp usd(text), do: Amount.of("USD", text)

  describe "a price before" do
    test "is held against the price by its worth" do
      world = live(shop(), :mug, price: "9.00")

      world
      |> act(
        "10.00 before 9.00",
        &reprice(&1, :mug, %{price: usd("9.00"), compare_at: usd("10.00")})
      )
      |> assert_ok()
      |> act(
        "9.00 before 10.00",
        &reprice(&1, :mug, %{price: usd("10.00"), compare_at: usd("9.00")})
      )
      |> assert_refused("higher than the price")
      |> act("the same, written shorter", fn world ->
        reprice(world, :mug, %{price: usd("10.00"), compare_at: Money.new(:USD, 10)})
      end)
      |> assert_refused("higher than the price")
    end
  end

  describe "the money of the store" do
    test "is the only one, for a price, the price before and the cost" do
      world = live(shop(), :mug, price: "9.00")

      world
      |> act("a price in euros", &reprice(&1, :mug, %{price: Amount.of("EUR", 9)}))
      |> assert_refused("in another currency than the store charges in")
      |> act("a price before in yen", fn world ->
        reprice(world, :mug, %{price: usd(9), compare_at: Amount.of("JPY", 1_000)})
      end)
      |> assert_refused("higher than the price")
      |> act("a cost in euros", fn world ->
        rows = [%{id: variant(world, :mug).id, cost: Amount.of("EUR", 1)}]
        save(world, :mug, %{content: %{variants: rows}})
      end)
      |> assert_refused("in another currency than the store charges in")
    end

    test "is held by the table too, whatever writes to it" do
      world = live(shop(), :mug, price: "9.00")
      id = Ecto.UUID.dump!(variant(world, :mug).id)

      for {column, value} <- [{"cost", "(EUR,1.00)"}, {"price", "(USD,0.00)"}] do
        assert {:error, %{postgres: %{code: :check_violation}}} =
                 Repo.transaction(fn repo ->
                   case repo.query(
                          "UPDATE mishka_commerce_variants SET #{column} = '#{value}' WHERE id = $1",
                          [id],
                          mode: :savepoint
                        ) do
                     {:error, error} -> repo.rollback(error)
                     {:ok, _written} -> :written
                   end
                 end)
      end
    end
  end

  describe "the most a price may be" do
    test "is enough for a laptop in rial, said as an amount, and held by the table" do
      world = world() |> store(:tehran, currency: "IRR") |> person(:owner)
      most = Amount.of("IRR", Amount.most())
      over = Money.add!(most, Amount.least("IRR"))
      world = live(world, :laptop, price: "2500000000")

      world
      |> act("the most", &reprice(&1, :laptop, %{price: most}))
      |> assert_ok()
      |> act("a little over", &reprice(&1, :laptop, %{price: over}))
      |> assert_refused("is at most IRR")

      assert {:error, %{postgres: %{constraint: "variant_most"}}} =
               Repo.query(
                 "UPDATE mishka_commerce_variants SET price = '(IRR,1000000000000.01)' WHERE id = $1",
                 [Ecto.UUID.dump!(variant(world, :laptop).id)],
                 mode: :savepoint
               )
    end

    test "is no limit of a sum: thousands of such lines, in memory and in the database" do
      most = Amount.of("IRR", Amount.most())
      sum = Amount.of("IRR", 25_000 * Amount.most())
      assert Amount.sum(List.duplicate({most, 5}, 5_000)) == sum

      assert Amount.compare(
               Enum.reduce(Amount.share(sum, List.duplicate(1, 7)), &Money.add!/2),
               sum
             ) == :eq

      %{rows: [[added]]} =
        Repo.query!(
          "SELECT sum(('IRR', #{Amount.most()})::money_with_currency) FROM generate_series(1, 25000)"
        )

      assert Amount.same?(Ash.Type.cast_stored(Amount, added, []) |> elem(1), sum)
    end
  end

  describe "a list by price" do
    setup do
      world =
        @misleading
        |> Stream.with_index()
        |> Enum.reduce(shop(), fn {price, n}, world -> live(world, :"p#{n}", price: price) end)

      %{world: world}
    end

    defp in_order(world, sort) do
      Product
      |> Ash.Query.for_read(:public_shelf, %{language: "en", order: sort}, as(world))
      |> Ash.read!()
      |> Enum.map(&Amount.plain(&1.price_from))
    end

    test "is in the order of the worth", %{world: world} do
      assert in_order(world, :price_up) == ["0.99", "9.00", "10.00", "100.00", "1000.00"]
      assert in_order(world, :price_down) == ["1000.00", "100.00", "10.00", "9.00", "0.99"]
    end

    test "of a collection is in that order too, on the site and on its page", %{world: world} do
      world = collection(world, :all, rules: [{"price", "over", "0.50"}], sort: :price_down)
      down = ["1000.00", "100.00", "10.00", "9.00", "0.99"]
      by_id = Map.new(1..5, &{thing(world, :"p#{&1 - 1}").id, Enum.at(@misleading, &1 - 1)})

      rows =
        CollectionRow
        |> Ash.Query.for_read(:read, %{}, as(world))
        |> Collections.rows(thing(world, :all).id, as(world)[:actor])
        |> Ash.read!()

      assert Enum.map(rows, &by_id[&1.id]) == down
      assert world |> contents(:all) |> Enum.map(&by_id[thing(world, &1).id]) == down
    end

    test "a rule of a collection narrows by the worth", %{world: world} do
      fits = fn op, price ->
        world |> collection(:some, rules: [{"price", op, price}]) |> contents(:some) |> length()
      end

      assert fits.("under", "10.00") == 2
      assert fits.("over", "9.00") == 3
    end

    test "is narrowed by the worth", %{world: world} do
      between = fn least, most ->
        Product
        |> Ash.Query.for_read(
          :public_shelf,
          %{language: "en", order: :price_up, least: usd(least), most: usd(most)},
          as(world)
        )
        |> Ash.read!()
        |> Enum.map(&Amount.plain(&1.price_from))
      end

      assert between.("9", "10") == ["9.00", "10.00"]
      assert between.("9.01", "100") == ["10.00", "100.00"]
    end

    test "is read through the index of the amount", %{world: world} do
      products =
        Product
        |> Ash.Query.for_read(:read, %{}, as(world))
        |> Ash.Query.filter(status == :live and price_from[:amount] <= ^Decimal.new(10))
        |> Ash.Query.sort(price_from_worth: :asc_nils_last, id: :asc)
        |> Ash.Query.limit(2)

      variants =
        Variant
        |> Ash.Query.for_read(:read, %{}, as(world))
        |> Ash.Query.filter(
          product_id == ^thing(world, :p0).id and active and price[:amount] >= ^Decimal.new(1)
        )
        |> Ash.Query.sort(price_worth: :asc_nils_last)

      assert plan(products) =~ "mishka_commerce_products_price_index"
      assert plan(variants) =~ "mishka_commerce_variants_price_index"
    end

    defp plan(query) do
      {:ok, query} = Ash.data_layer_query(query)
      {sql, values} = SQL.to_sql(:all, Repo, query.query)

      {:ok, plan} =
        Repo.transaction(fn ->
          Repo.query!("SET LOCAL enable_seqscan = off")
          Repo.query!("SET LOCAL enable_bitmapscan = off")
          Repo.query!("SET LOCAL enable_sort = off")
          Repo.query!("EXPLAIN " <> sql, values).rows
        end)

      Enum.join(List.flatten(plan), "\n")
    end
  end

  test "the file of the products writes an amount as a program reads it" do
    world = live(shop(), :mug, variants: [%{price: "1250.50", compare_at: "2000", cost: "9.00"}])

    file =
      %{columns: ["price", "price_before", "cost"]}
      |> ProductExport.stream(as(world))
      |> Enum.to_list()
      |> IO.iodata_to_binary()

    assert file =~ "1250.50,2000.00,9.00"
  end

  test "a set is the sum of its parts less its percent, and at least the smallest amount" do
    assert SetPrice.sum([{usd("9.99"), 2}, {usd("0.05"), 1}], 10) == usd("18.03")
    assert SetPrice.sum([{usd("0.01"), 1}], 90) == usd("0.01")
    assert SetPrice.sum([{Amount.of("JPY", 999), 1}], 50) == Amount.of("JPY", 500)
    assert SetPrice.sum([{Amount.of("KWD", "1.001"), 1}], 50) == Amount.of("KWD", "0.501")
  end
end
