# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.ListsTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Sales, only: [now: 2, sold: 3]
  import MishkaCommerce.Test.Stock, only: [assert_adds_up: 1, hold: 3, shelf: 2, stocked: 3]

  require Ash.Query

  alias MishkaCommerce.Amount
  alias MishkaCommerce.{Catalogue, Test}
  alias MishkaCommerce.Catalogue.Product

  @many [:mishka_cms, :commerce_catalogue, :many]

  defp shop do
    world()
    |> store(:kiln)
    |> live(:mug,
      type: "Drinkware",
      price: 2800,
      options: [%{name: "Glaze", values: ["Oat", "Moss"]}]
    )
    |> live(:vase, type: "Home", price: 2400)
    |> draft(:holder, type: "Home", photos: [])
    |> person(:owner)
  end

  test "the tabs and the tiles are counted in five queries, for one store and for all" do
    world = shop() |> store(:tea) |> live(:bowl) |> store(:kiln) |> person(:owner)
    world = world |> stocked({:mug, %{"Glaze" => "Oat"}}, 30)

    counted = %{
      all: 3,
      live: 2,
      draft: 1,
      hidden: 0,
      waiting: 0,
      sets: 0,
      archived: 0,
      loose: 2,
      variants: 3,
      low: 2,
      sold_out: 1,
      low_variants: 2,
      sold_out_variants: 2
    }

    {counts, queries} = Test.queries(fn -> Catalogue.counts(as(world)) end)
    assert counts == counted
    assert queries <= 5

    master = Catalogue.counts(actor: world |> person(:master) |> person())
    assert master.live >= 3

    assert %{all: 0, low: 0, variants: 0} = Catalogue.counts(as(person(world, :packer)))
  end

  describe "the counts stay right in their own store" do
    @oat {:mug, %{"Glaze" => "Oat"}}

    setup do
      world = shop() |> stocked(@oat, 30) |> stocked(:vase, 1)
      other = world() |> store(:tea) |> live(:mug, price: 900) |> stocked(:mug, 1)
      %{world: world, other: person(other, :owner)}
    end

    defp counts(world, keys), do: world |> as() |> Catalogue.counts() |> Map.take(keys)

    defp assert_counts(world, counts) do
      assert counts(world, Keyword.keys(counts)) == Map.new(counts)
      assert_adds_up(world)
    end

    defp line(world, name) do
      %{id: id, product_id: product} = variant(world, name)
      costs = %{quantity: 1, unit_minor: 5000, total_minor: 5000}
      Map.merge(costs, %{reference: "one", name: "A", product_id: product, variant_id: id})
    end

    defp moved(world, name, action) do
      ids = [thing(world, name).id]
      assert %{done: ^ids, refused: []} = Catalogue.each_product(ids, action, as(world))
      world
    end

    test "after an order and its cancel", %{world: world, other: other} do
      world
      |> assert_counts(low: 2, sold_out: 0, low_variants: 2, sold_out_variants: 1)
      |> sold(:sale, paid: false, lines: [line(world, :vase)])
      |> assert_counts(low: 2, sold_out: 1, low_variants: 2, sold_out_variants: 2)
      |> tap(fn world ->
        order = now(world, :sale)
        {:ok, _ended} = MishkaCommerce.cancel_order(order, %{end_reason: "No"}, as(world))
      end)
      |> assert_counts(low: 2, sold_out: 0, low_variants: 2, sold_out_variants: 1)

      assert_counts(other, live: 1, low: 1, sold_out: 0, variants: 1, sold_out_variants: 0)
    end

    test "after a checkout, units that come, and another number to be low from", context do
      %{world: world, other: other} = context
      {:ok, _hold} = hold(world, :ana, vase: 1)
      assert_counts(world, sold_out: 1, sold_out_variants: 2)
      world |> stocked(:vase, 50) |> assert_counts(low: 1, low_variants: 1, sold_out_variants: 1)

      {:ok, _shelf} = MishkaCommerce.set_low_from(shelf(world, :vase), 60, as(world))
      assert_counts(world, low: 2, low_variants: 2, sold_out_variants: 1)

      {:ok, _variant} = MishkaCommerce.set_low_mark(variant(world, :vase), 5, as(world))
      assert_counts(world, low: 1, low_variants: 1)
      assert_counts(other, low: 1, low_variants: 1, sold_out: 0)
    end

    test "after a product is archived, back, hidden and live again", %{world: world, other: other} do
      world
      |> moved(:mug, :archive)
      |> assert_counts(all: 2, live: 1, archived: 1, low: 1, variants: 1, sold_out_variants: 0)
      |> moved(:mug, :restore)
      |> assert_counts(all: 3, archived: 0)
      |> moved(:mug, :publish)
      |> assert_counts(live: 2, low: 2, variants: 3, sold_out_variants: 1)
      |> moved(:mug, :hide)
      |> assert_counts(all: 3, live: 1, hidden: 1, variants: 1)

      assert_counts(other, all: 1, live: 1, hidden: 0, archived: 0, variants: 1)
    end

    test "after a price that puts it in a collection, and a stock nobody counts", context do
      %{world: world, other: other} = context
      world = world |> collection(:cheap, rules: [{"price", "under", 2000}])
      assert_counts(world, loose: 2)

      MishkaCommerce.reprice_variant!(
        variant(world, :vase),
        %{price: money_of(world, 1500)},
        as(world)
      )

      assert_counts(world, loose: 1)

      {:ok, _mug} = save(world, :mug, %{count_stock: false})
      assert_counts(world, low: 1, low_variants: 1, sold_out_variants: 0, variants: 3)
      assert_counts(other, loose: 1, low: 1)
    end

    test "of sets, which run out with their parts, and of who waits", context do
      %{world: world, other: other} = context
      world = live(world, :box, parts: [vase: 1], price: 9000)
      assert_counts(world, sets: 1, live: 3, low: 3, low_variants: 3, sold_out_variants: 1)
      {:ok, _hold} = hold(world, :ana, vase: 1)
      assert_counts(world, sold_out: 2, sold_out_variants: 3)
      assert_counts(other, sets: 0, sold_out: 0, waiting: 0)
    end
  end

  test "a search looks at every language's name and tagline, the type, the SKU and the values" do
    world = shop()
    mug = thing(world, :mug)
    [%{name: name}] = read(world, :mug, :texts)

    texts = [
      %{language: "en", name: name},
      %{language: "es", name: "Taza", tagline: "Hecha a mano"}
    ]

    world = act(world, "translates", &save(&1, :mug, %{content: %{texts: texts}}))
    sku = variant(world, :mug).sku

    found = fn text ->
      Product
      |> Ash.Query.filter(found_by(text: ^text))
      |> Ash.read!(as(world))
      |> Enum.map(& &1.id)
    end

    for text <- ["MUG", "taza", "a MANO", "drinkw", String.downcase(sku), "moss"],
        do: assert(found.(text) == [mug.id], "#{text} does not find the mug")

    for text <- ["glaze", "moss%", "nothing"], do: assert(found.(text) == [])
  end

  test "a row of the list costs no query of its own" do
    world = shop()

    load = [
      :variant_count,
      :price_from,
      :price_to,
      :is_set,
      :language_states,
      name_in: %{language: "en"},
      main_photo: [:picture]
    ]

    list = fn world ->
      fn ->
        Product
        |> Ash.Query.sort([{:name_in, {%{language: "en"}, :asc}}])
        |> Ash.Query.load(load)
        |> Ash.read!(as(world))
      end
    end

    {rows, three} = Test.queries(list.(world))
    assert [_one, _two, _three] = rows
    assert Enum.sort_by(rows, & &1.name_in) == rows

    assert %{variant_count: 2, price_from: from, is_set: false} =
             Enum.find(rows, &(&1.type == "Drinkware"))

    assert from == Amount.of("USD", 28)

    more = world |> live(:cup) |> live(:plate, parts: [vase: 2]) |> person(:owner)
    {_rows, five} = Test.queries(list.(more))
    assert five == three
  end

  test "each type of the store is given once" do
    assert shop() |> as() |> MishkaCommerce.list_product_types!() |> Enum.map(& &1.type) ==
             ["Drinkware", "Home"]
  end

  test "many are set live at once, and one that lacks something is named and stops no other" do
    world = shop() |> draft(:cup)
    Test.watch_telemetry([@many], site_id(world))
    ids = for name <- [:holder, :cup], do: thing(world, name).id
    [%{name: name}] = read(world, :holder, :texts)

    assert %{done: [done], refused: [%{id: id, name: ^name, error: error}]} =
             Catalogue.each_product(ids, :publish, as(world))

    assert [id, done] == ids
    assert Exception.message(error) =~ "before it goes live"

    site_id = site_id(world)

    assert_received {:telemetry, @many, %{done: 1, refused: 1},
                     %{action: :publish, site_id: ^site_id}}

    assert %{done: []} = Catalogue.each_product([Ash.UUID.generate()], :archive, as(world))

    assert_raise ArgumentError, fn ->
      Catalogue.each_product(Enum.map(1..101, fn _n -> Ash.UUID.generate() end), :hide, as(world))
    end
  end

  test "prices typed in a list are saved, but one that somebody changed meanwhile" do
    world = shop()
    [oat, moss] = variants(world, :mug)
    MishkaCommerce.reprice_variant!(moss, %{price: money_of(world, 100)}, as(world))

    prices = [
      %{
        id: oat.id,
        version: oat.version,
        price: money_of(world, 3000),
        compare_at: money_of(world, 3500)
      },
      %{id: moss.id, version: moss.version, price: money_of(world, 3000)}
    ]

    assert %{done: [done], refused: [%{id: refused}]} = Catalogue.reprice(prices, as(world))
    assert [done, refused] == [oat.id, moss.id]

    assert [saved, kept] = variants(world, :mug)

    assert Enum.map([saved.price, saved.compare_at, kept.price], &Amount.plain/1) ==
             ["30.00", "35.00", "1.00"]
  end

  test "prices of stores in different currencies are put in order currency by currency" do
    kiln =
      world()
      |> store(:kiln, currency: "USD")
      |> live(:mug, price: 2500)
      |> live(:cup, price: 900)

    dar = kiln |> store(:dar, currency: "AED") |> live(:pot, price: 6000)
    wanted = [thing(dar, :pot).id, thing(kiln, :cup).id, thing(kiln, :mug).id]

    ids =
      Product
      |> Ash.Query.for_read(:master_read, %{}, actor: dar |> person(:master) |> person())
      |> Catalogue.ProductList.narrow(:order, "price")
      |> Ash.read!()
      |> Enum.map(& &1.id)

    assert Enum.filter(ids, &(&1 in wanted)) == wanted
  end
end
