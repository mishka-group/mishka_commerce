# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.CollectionTest do
  @moduledoc "What is in a collection, who may change it, where the site shows it, and what hears of it."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock, only: [hold: 3, ship: 4, stocked: 3, take: 3]

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Collections, Product}

  @before_delete "commerce:collection:before_delete"

  setup do
    world =
      world()
      |> store(:kiln)
      |> person(:owner)
      |> live(:mug,
        price: 2800,
        type: "Mugs",
        options: [%{name: "Glaze", values: ["Sea", "Sand"]}]
      )
      |> live(:bowl, price: 4200, type: "Bowls")
      |> live(:vase, price: 6000)

    %{world: world}
  end

  defp does(world, name, what, fun),
    do: act(world, what, &fun.(thing(&1, name), as(&1)), keep: name)

  defp makes(world, facts),
    do:
      act(world, "makes a collection", &MishkaCommerce.create_collection(facts, as(&1)),
        keep: :new
      )

  defp ids(world, names), do: Enum.map(names, &thing(world, &1).id)

  defp fits(world, rules, match \\ :all),
    do: world |> collection(:rule, rules: rules, match: match, sort: :price_up) |> contents(:rule)

  describe "one that fills itself" do
    test "by price, in the currency's smallest unit", %{world: world} do
      assert fits(world, [{"price", "under", 4200}]) == [:mug]
      assert fits(world, [{"price", "over", 4200}]) == [:vase]
      assert fits(world, [{"price", "over", 2799}]) == [:mug, :bowl, :vase]
    end

    test "by an option of a variant on sale, a type and a word, whatever their letters", %{
      world: world
    } do
      assert fits(world, [{"option", "is", "sEA"}]) == [:mug]
      assert fits(world, [{"option", "is", "Se"}]) == []
      assert fits(world, [{"type", "is", "bowls"}]) == [:bowl]
      assert fits(world, [{"text", "has", "VAS"}]) == [:vase]
      assert fits(world, [{"text", "has", "100%"}]) == []
    end

    test "with every rule or with one of them", %{world: world} do
      rules = [{"type", "is", "Mugs"}, {"price", "over", 5000}]
      assert fits(world, rules) == []
      assert fits(world, rules, :any) == [:mug, :vase]
    end

    test "holds live products alone, and is right the moment one changes", %{world: world} do
      world =
        world |> draft(:cup, price: 900) |> collection(:cheap, rules: [{"price", "under", 3000}])

      assert contents(world, :cheap) == [:mug]

      %{id: id} = variant(world, :bowl)

      world =
        act(
          world,
          "lowers a price",
          &save(&1, :bowl, %{content: %{variants: [%{id: id, price: 2000}]}})
        )

      assert world |> assert_ok() |> contents(:cheap) |> Enum.sort() == [:bowl, :mug]
    end

    test "looks at what is left", %{world: world} do
      rules = [{"stock", "left", nil}]
      world = world |> stocked(:mug, 4)
      found = fits(world, rules)
      assert :mug in found and :bowl not in found

      # A visitor can order one that is sold ahead, so it is in, as it is on the site.
      {:ok, _saved} =
        save(world, :bowl, %{sold_out_way: :pre_order, pre_order_ship_by: ~D[2099-01-01]})

      assert :bowl in fits(world, rules)
    end

    test "a value that looks like SQL is a value", %{world: world} do
      for text <- ["' OR 1=1 --", "%", "\\", "$1", "Sea' "],
          field <- ["option", "type", "text"] do
        op = if field == "text", do: "has", else: "is"
        assert fits(world, [{field, op, text}]) == []
      end
    end

    test "says how many each rule fits, and what misses one", %{world: world} do
      world = collection(world, :two, rules: [{"price", "under", 5000}, {"type", "is", "Mugs"}])
      two = thing(world, :two)

      assert Collections.fits(two) ==
               %{live: 3, all: {:exact, 1}, each: [exact: 2, exact: 1]}

      assert [{%{id: id}, %{"field" => "type"}}] = Collections.just_outside(two)
      assert [id] == ids(world, [:bowl])
      assert Collections.just_outside(%{two | match: :any}) == []
    end

    test "needs one to eight rules that say something", %{world: world} do
      facts = &%{name: &1, kind: :rule, rules: rules(world, &2)}
      world |> makes(facts.("None", [])) |> assert_refused("one to eight")
      world |> makes(facts.("Gone", [{"season", "is", "May"}])) |> assert_refused("another look")
      world |> makes(facts.("Free", [{"price", "under", 0}])) |> assert_refused("another look")

      world
      |> makes(facts.("Many", for(n <- 1..9, do: {"price", "under", n})))
      |> assert_refused("one to eight")
    end

    test "a rule is added and taken away, and the last one stays", %{world: world} do
      [cheap, mugs] = rules(world, [{"price", "under", 5000}, {"type", "is", "Mugs"}])

      world =
        world
        |> collection(:kept, rules: [{"price", "under", 5000}])
        |> does(:kept, "adds", &MishkaCommerce.add_collection_rule(&1, [mugs], &2))
        |> assert_ok()

      world
      |> does(:kept, "adds it twice", &MishkaCommerce.add_collection_rule(&1, [mugs], &2))
      |> assert_refused("has this rule already")

      world
      |> does(:kept, "drops", &MishkaCommerce.drop_collection_rule(&1, cheap, &2))
      |> assert_ok()
      |> does(:kept, "drops the last", &MishkaCommerce.drop_collection_rule(&1, mugs, &2))
      |> assert_refused("needs one rule")

      world
      |> does(
        :kept,
        "puts one in",
        &MishkaCommerce.add_to_collection(&1, ids(world, [:vase]), &2)
      )
      |> assert_refused("fills itself")
    end
  end

  describe "one kept by hand" do
    setup %{world: world}, do: %{world: collection(world, :table, products: [:vase, :mug])}

    test "keeps its order, a draft too", %{world: world} do
      world = draft(world, :cup)

      world =
        world
        |> does(
          :table,
          "adds",
          &MishkaCommerce.add_to_collection(&1, ids(world, [:mug, :cup]), &2)
        )
        |> assert_ok()

      assert contents(world, :table) == [:vase, :mug, :cup]

      world =
        does(world, :table, "adds at a place", fn table, opts ->
          MishkaCommerce.add_to_collection(table, ids(world, [:bowl]), %{at: 1}, opts)
        end)

      assert contents(world, :table) == [:vase, :bowl, :mug, :cup]
    end

    test "each is moved up and down, and past the end is the end", %{world: world} do
      world =
        does(
          world,
          :table,
          "adds",
          &MishkaCommerce.add_to_collection(&1, ids(world, [:bowl]), &2)
        )

      moved = fn world, name, to ->
        [id] = ids(world, [name])

        world
        |> does(:table, "moves", &MishkaCommerce.place_in_collection(&1, id, to, &2))
        |> assert_ok()
      end

      world = moved.(world, :bowl, 0)
      assert contents(world, :table) == [:bowl, :vase, :mug]
      world = moved.(world, :bowl, 1)
      assert contents(world, :table) == [:vase, :bowl, :mug]
      world = moved.(world, :vase, 99)
      assert contents(world, :table) == [:bowl, :mug, :vase]
    end

    test "one is taken out, and the product stays", %{world: world} do
      [id] = ids(world, [:vase])

      world =
        world
        |> does(:table, "takes out", &MishkaCommerce.take_from_collection(&1, id, &2))
        |> assert_ok()

      assert contents(world, :table) == [:mug]
      assert {:ok, _} = MishkaCommerce.get_product(id, as(world))

      world
      |> does(:table, "moves it", &MishkaCommerce.place_in_collection(&1, id, 0, &2))
      |> assert_refused("not in this collection")
    end

    test "takes no archived product and none of another store", %{world: world} do
      world =
        world
        |> store(:matcha)
        |> person(:owner)
        |> live(:whisk)
        |> store(:kiln)
        |> person(:owner)

      world
      |> does(:table, "adds", &MishkaCommerce.add_to_collection(&1, ids(world, [:whisk]), &2))
      |> assert_refused("not of this store")

      world
      |> does(
        :table,
        "adds a rule",
        &MishkaCommerce.add_collection_rule(&1, rules(world, [{"type", "is", "a"}]), &2)
      )
      |> assert_refused("no rules")
    end
  end

  describe "its name and its address" do
    test "one name a store, whatever its letters, and an address that stays", %{world: world} do
      world = world |> makes(%{name: "Winter  mugs "}) |> assert_ok()
      assert %{name: "Winter mugs", slug: "winter-mugs"} = thing(world, :new)

      world |> makes(%{name: "winter MUGS"}) |> assert_refused("another collection")
      world |> makes(%{name: String.duplicate("a", 41)}) |> assert_refused()
      world |> makes(%{name: " "}) |> assert_refused("required")

      world =
        does(world, :new, "renames", &MishkaCommerce.update_collection(&1, %{name: "Snow"}, &2))

      assert %{name: "Snow", slug: "winter-mugs"} = thing(world, :new)
      assert %{slug: "winter-mugs-2"} = world |> makes(%{name: "Winter mugs"}) |> thing(:new)
    end

    test "its words in the site's other languages alone, each once", %{world: world} do
      world = world |> makes(%{name: "Mugs"}) |> assert_ok()
      text = &%{"language" => &1, "name" => "x"}

      says = fn world, texts ->
        does(world, :new, "says", &MishkaCommerce.update_collection(&1, %{texts: texts}, &2))
      end

      world |> says.([text.(main(world))]) |> assert_refused("not another one")
      world |> says.([text.("xx")]) |> assert_refused("not another one")
      world |> says.([%{"language" => "fa", "address" => "x"}]) |> assert_refused()
    end
  end

  describe "where the site shows it" do
    test "the menu has an order, and hiding is stronger", %{world: world} do
      world = Enum.reduce([:one, :two, :three], world, &collection(&2, &1, in_menu: true))

      menu = fn world ->
        Enum.map(MishkaCommerce.public_menu_collections!(tenant: site_id(world)), & &1.id)
      end

      assert menu.(world) == ids(world, [:one, :two, :three])

      world =
        world
        |> does(:three, "moves", &MishkaCommerce.move_collection_in_menu(&1, 0, &2))
        |> assert_ok()

      assert menu.(world) == ids(world, [:three, :one, :two])

      world = does(world, :one, "hides", &MishkaCommerce.show_collection(&1, %{hidden: true}, &2))
      assert menu.(world) == ids(world, [:three, :two])
      world = does(world, :two, "moves", &MishkaCommerce.move_collection_in_menu(&1, 0, &2))
      assert menu.(world) == ids(world, [:two, :three])

      world = does(world, :one, "home", &MishkaCommerce.show_collection(&1, %{on_home: true}, &2))
      refute thing(world, :one).hidden

      world
      |> does(:one, "leaves", &MishkaCommerce.show_collection(&1, %{in_menu: false}, &2))
      |> assert_ok()
      |> does(:one, "moves", &MishkaCommerce.move_collection_in_menu(&1, 0, &2))
      |> assert_refused("not in the menu")
    end

    test "a visitor reads what is shown, and never the rules", %{world: world} do
      world =
        world
        |> collection(:open, rules: [{"price", "under", 9000}])
        |> collection(:closed, hidden: true)
        |> person(:visitor)

      assert [%{rules: %Ash.NotLoaded{}, name: name}] =
               MishkaCommerce.public_collections!(as(world))

      asked = [query: [load: [:rules]]] ++ as(world)
      assert [%{rules: %Ash.ForbiddenField{}}] = MishkaCommerce.public_collections!(asked)

      assert name == thing(world, :open).name
      assert MishkaCommerce.public_collection!(thing(world, :closed).slug, as(world)) == nil
      assert MishkaCommerce.list_collections!(as(world)) == []
    end
  end

  describe "what a visitor finds on the page of one" do
    defp found(world, name, given \\ %{}, opts \\ []) do
      names = for {name, %Product{id: id}} <- world.things, into: %{}, do: {id, name}

      thing(world, name).slug
      |> MishkaCommerce.public_products_in_collection!(
        given,
        opts ++ [tenant: site_id(world), actor: nil]
      )
      |> Enum.map(&names[&1.id])
    end

    test "is what is live in it, in its order, by hand and by a rule", %{world: world} do
      world =
        world
        |> draft(:cup, price: 900)
        |> collection(:table, products: [:vase, :cup, :mug])
        |> collection(:dear, rules: [{"price", "over", 3000}], sort: :price_down)

      assert found(world, :table) == [:vase, :mug]
      assert found(world, :dear) == [:vase, :bowl]
      assert found(world, :dear, %{}, query: [limit: 1, offset: 1]) == [:bowl]

      assert found(world, :dear, %{}, query: [sort_input: "published_at"]) == [:bowl, :vase]
    end

    test "is nothing of one that is hidden, deleted or another store's", %{world: world} do
      world =
        world
        |> collection(:hidden, products: [:mug], hidden: true)
        |> collection(:gone, rules: [{"price", "over", 1}])
        |> does(:gone, "deletes", &MishkaCommerce.remove_collection/2)
        |> collection(:table, products: [:mug])

      assert found(world, :hidden) == []
      assert found(world, :gone) == []
      assert found(world, :table) == [:mug]
      assert world |> store(:tea) |> live(:whisk) |> found(:table) == []
    end

    test "never has a closed field, and none can be sorted or filtered by", %{world: world} do
      %{slug: slug} = world |> collection(:table, products: [:mug]) |> thing(:table)
      opts = [tenant: site_id(world), actor: nil]

      asked =
        Product
        |> Ash.Query.for_read(:public_in_collection, %{slug: slug}, opts)
        |> Ash.Query.ensure_selected([:tags, :kind_data, :draft_step])

      assert [%{} = mug] = Ash.read!(asked)

      for field <- [:tags, :kind_data, :draft_step],
          do: assert(%Ash.ForbiddenField{} = Map.fetch!(mug, field))

      for query <- [[sort_input: "tags"], [filter_input: %{tags: %{is_nil: false}}]],
          do:
            assert(
              {:error, _refused} =
                MishkaCommerce.public_products_in_collection(slug, %{}, [{:query, query} | opts])
            )
    end

    test "in a language is the same, whatever is written there", %{world: world} do
      [main, other | _more] = world |> site_id() |> Languages.site()

      world =
        for name <- [:mug, :bowl], reduce: world do
          world ->
            [text] = read(world, name, :texts)
            words = [%{language: main, name: text.name}, %{language: other, name: "x #{name}"}]
            act(world, "writes", &save(&1, name, %{content: %{texts: words}}), keep: name)
        end

      world =
        world
        |> act("shows it", fn world ->
          MishkaCommerce.set_product_language(thing(world, :mug), other, :live, as(world))
        end)
        |> assert_ok()
        |> collection(:all, rules: [{"price", "over", 1}], sort: :price_up)

      assert found(world, :all) == [:mug, :bowl, :vase]
      assert found(world, :all, %{language: main}) == [:mug, :bowl, :vase]
      assert found(world, :all, %{language: other}) == [:mug, :bowl, :vase]
      assert found(world, :all, %{language: "xx"}) == [:mug, :bowl, :vase]
    end

    test "has what this store sent most of lately first, then the newest", %{world: world} do
      sent = fn world, cart, lines ->
        world
        |> act("holds", &hold(&1, cart, lines))
        |> act("orders", &take(&1, cart, lines))
        |> act("sends", &ship(&1, cart, :parcel, lines))
        |> assert_ok()
      end

      world =
        world
        |> stocked(:mug, 9)
        |> stocked(:bowl, 9)
        |> collection(:all, rules: [{"price", "over", 1}], sort: :best)

      assert found(world, :all) == [:vase, :bowl, :mug]

      world = world |> sent.(:ana, mug: 3, bowl: 1) |> sent.(:ben, bowl: 1)
      assert found(world, :all) == [:mug, :bowl, :vase]
    end

    test "leaves out what is sold out, in a store that hides it", %{world: world} do
      world =
        world
        |> stocked(:mug, 4)
        |> collection(:all, rules: [{"price", "over", 1}], sort: :price_up)
        |> setting("commerce.stock.hide_sold_out", true)

      assert found(world, :all) == [:mug]
    end
  end

  describe "deleting one" do
    test "and bringing it back with all it had", %{world: world} do
      world =
        world
        |> collection(:table, products: [:vase, :mug], in_menu: true)
        |> hear("commerce:collection:deleted")
        |> hear("commerce:collection:created")
        |> does(:table, "deletes", &MishkaCommerce.remove_collection/2)
        |> assert_told("commerce:collection:deleted")

      assert MishkaCommerce.list_collections!(as(world)) == []
      assert MishkaCommerce.public_menu_collections!(tenant: site_id(world)) == []

      world
      |> makes(%{name: thing(world, :table).name})
      |> assert_ok()
      |> does(:new, "deletes", &MishkaCommerce.remove_collection/2)

      world =
        world
        |> does(:table, "brings back", &MishkaCommerce.restore_collection/2)
        |> assert_told("commerce:collection:created")

      assert contents(world, :table) == [:vase, :mug]
    end

    test "is refused by a plugin, and by one that raises", %{world: world} do
      deletes =
        &does(&1, :table, "deletes", fn table, opts ->
          MishkaCommerce.remove_collection(table, opts)
        end)

      world = collection(world, :table)

      world
      |> answer(@before_delete, fn _collection -> {:refuse, "The winter sale needs it."} end)
      |> deletes.()
      |> assert_refused("winter sale")
    end

    @tag :capture_log
    test "is refused while a plugin that is asked raises", %{world: world} do
      world
      |> collection(:table)
      |> answer(@before_delete, fn _ -> raise "no" end)
      |> does(:table, "deletes", &MishkaCommerce.remove_collection/2)
      |> assert_refused()
    end
  end

  test "who may not manage products changes nothing and reads nothing", %{world: world} do
    world =
      world
      |> collection(:table, products: [:mug])
      |> person(:seller, ["admin:dashboard:commerce:discount"])

    [id] = ids(world, [:vase])

    assert {:error, %Ash.Error.Forbidden{}} =
             MishkaCommerce.create_collection(%{name: "Mine"}, as(world))

    for {what, fun} <- [
          {"renames", &MishkaCommerce.update_collection(&1, %{name: "Mine"}, &2)},
          {"shows", &MishkaCommerce.show_collection(&1, %{on_home: true}, &2)},
          {"arranges", &MishkaCommerce.arrange_collection(&1, %{sort: :name}, &2)},
          {"adds", &MishkaCommerce.add_to_collection(&1, [id], &2)},
          {"takes out", &MishkaCommerce.take_from_collection(&1, id, &2)},
          {"deletes", &MishkaCommerce.remove_collection/2},
          {"brings back", &MishkaCommerce.restore_collection/2}
        ],
        do: world |> does(:table, what, fun) |> assert_forbidden()
  end

  test "each change is announced and told", %{world: world} do
    world
    |> hear("commerce:collection:created")
    |> hear("commerce:collection:updated")
    |> makes(%{name: "Mugs"})
    |> assert_told("commerce:collection:created", &(&1.collection.name == "Mugs"))
    |> assert_announced("products", :created)
    |> does(:new, "hides", &MishkaCommerce.show_collection(&1, %{hidden: true}, &2))
    |> assert_told("commerce:collection:updated")
    |> assert_announced("products", :changed)
  end

  defp sql_of(fun) do
    me = self()
    id = make_ref()
    event = MishkaCommerce.Repo.config()[:telemetry_prefix] ++ [:query]
    :ok = :telemetry.attach(id, event, &__MODULE__.heard/4, me)
    fun.()
    :telemetry.detach(id)
    all_asked([])
  end

  @doc false
  def heard(_event, _measurements, %{query: sql}, test) when self() == test,
    do: send(test, {:asked, sql})

  def heard(_event, _measurements, _metadata, _test), do: :ok

  defp all_asked(found) do
    receive do
      {:asked, sql} -> all_asked([sql | found])
    after
      0 -> Enum.reverse(found)
    end
  end

  describe "many at once" do
    test "are counted and pictured in a number of queries that does not grow", %{world: world} do
      world =
        Enum.reduce(1..12, world, fn n, world ->
          world
          |> collection(:"rule#{n}", rules: [{"price", "under", 3000 + n}])
          |> collection(:"hand#{n}", products: [:vase, :mug])
        end)

      few = MishkaCommerce.list_collections!(as(world) ++ [query: [limit: 2]])
      all = MishkaCommerce.list_collections!(as(world))

      load = &Ash.load!(&1, [:listed], as(world))
      {_few, some} = MishkaCommerce.Test.queries(fn -> load.(few) end)
      assert_queries(world, some, &tap(&1, fn _world -> load.(all) end))

      assert all |> Enum.map(&Collections.count/1) |> Enum.sort() ==
               List.duplicate({:exact, 1}, 12) ++ List.duplicate({:exact, 2}, 12)
    end

    test "a count stops at the most it was asked for, and asks for no order", %{world: world} do
      world =
        world
        |> collection(:cheap, rules: [{"price", "under", 9_000}], sort: :best)
        |> collection(:shut, products: [:mug, :vase], hidden: true)

      cheap = thing(world, :cheap)
      assert Collections.count(cheap) == {:exact, 3}
      assert Collections.count(cheap, :all, 3) == {:exact, 3}
      assert Collections.count(cheap, :all, 2) == {:at_least, 2}
      assert Collections.count(cheap, :shown, :every) == {:exact, 3}
      assert Collections.count(thing(world, :shut)) == {:exact, 2}
      assert Collections.count(thing(world, :shut), :shown) == {:exact, 0}

      [sql] = sql_of(fn -> Collections.count(cheap) end)
      assert sql =~ "LIMIT"
      refute sql =~ "ORDER BY" or sql =~ "CASE" or sql =~ "stock_levels"
    end

    test "every count is of one store, whatever another one has", %{world: world} do
      rules = [{"price", "under", 5000}, {"type", "is", "Mugs"}]

      kiln =
        world |> live(:loose, price: 9000) |> collection(:two, rules: rules, sort: :price_up)

      tea = world() |> store(:tea) |> person(:owner)

      tea =
        for name <- [:cup, :jug, :pot], reduce: tea do
          tea -> live(tea, name, price: 1000, type: "Mugs")
        end

      tea =
        tea
        |> live(:whisk, price: 900, type: "Tools")
        |> collection(:two, rules: rules, sort: :price_up)

      for {world, live, fit, each, outside, loose} <- [
            {kiln, 4, 1, [2, 1], 1, 3},
            {tea, 4, 3, [4, 3], 1, 1}
          ] do
        two = thing(world, :two)
        each = Enum.map(each, &{:exact, &1})
        assert Collections.count(two) == {:exact, fit}
        assert Collections.count(two, :shown, :every) == {:exact, fit}
        assert Collections.fits(two) == %{live: live, all: {:exact, fit}, each: each}
        assert length(Collections.just_outside(two)) == outside
        assert Collections.loose(as(world)) == {:exact, loose}
        assert %{all: 1} = Collections.counts(person(world))
      end
    end

    test "what stands beside a product is what the site shows, and drafts take no place", %{
      world: world
    } do
      world =
        world
        |> draft(:first)
        |> draft(:second)
        |> collection(:table, products: [:first, :second, :mug, :bowl, :vase])

      beside = fn world ->
        ids = world |> thing(:mug) |> Collections.beside(2) |> Enum.map(& &1.id)
        for name <- [:bowl, :vase], thing(world, name).id in ids, do: name
      end

      assert beside.(world) == [:bowl, :vase]

      assert world
             |> stocked(:vase, 1)
             |> setting("commerce.stock.hide_sold_out", true)
             |> beside.() == [:vase]
    end

    test "which collections products are in, and which are in none", %{world: world} do
      world =
        world
        |> collection(:cheap, rules: [{"price", "under", 3000}])
        |> collection(:table, products: [:mug, :bowl])
        |> collection(:gone, products: [:vase])
        |> does(:gone, "deletes", &MishkaCommerce.remove_collection/2)

      site_id = site_id(world)
      [mug, bowl, vase] = ids(world, [:mug, :bowl, :vase])
      [cheap, table] = ids(world, [:cheap, :table])

      assert Collections.ids_of([mug, bowl, vase], site_id) == %{
               mug => [cheap, table],
               bowl => [table]
             }

      assert %{all: 2, hand: 1, rule: 1, hidden: 0} = Collections.counts(person(world))
      assert Collections.loose(as(world)) == {:exact, 1}
      assert Collections.known?([cheap, cheap, table], site_id)
      refute Collections.known?(ids(world, [:gone]), site_id)
    end
  end
end
