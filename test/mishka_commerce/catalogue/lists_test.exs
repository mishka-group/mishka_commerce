# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.ListsTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock, only: [stocked: 3]

  require Ash.Query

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

  test "the tabs and the tiles are counted in three queries, for one store and for all" do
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
    assert queries <= 3

    master = Catalogue.counts(actor: world |> person(:master) |> person())
    assert master.live >= 3

    # A packer keeps the shelf, so the variants are theirs to count and the products are not.
    assert %{all: 0, low: 0, variants: 3} = Catalogue.counts(as(person(world, :packer)))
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

    for text <- ["glaze", "100%", "nothing"], do: assert(found.(text) == [])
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

    assert %{variant_count: 2, price_from: 2800, is_set: false} =
             Enum.find(rows, &(&1.type == "Drinkware"))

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
    MishkaCommerce.reprice_variant!(moss, %{price_minor: 100}, as(world))

    prices = [
      %{id: oat.id, version: oat.version, price_minor: 3000, compare_at_minor: 3500},
      %{id: moss.id, version: moss.version, price_minor: 3000}
    ]

    assert %{done: [done], refused: [%{id: refused}]} = Catalogue.reprice(prices, as(world))
    assert [done, refused] == [oat.id, moss.id]

    assert [%{price_minor: 3000, compare_at_minor: 3500}, %{price_minor: 100}] =
             variants(world, :mug)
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
