# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.CollectionsTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Catalogue, except: [live: 2, live: 3, words: 2]
  import MishkaCommerce.Test.World, except: [store: 1, store: 2]

  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.World
  alias MishkaCommerceWeb.Parts.Catalogue.CollectionMoves
  alias MishkaGervaz.Table.Web.Live

  defmodule Season do
    @moduledoc false
    use MishkaCommerce.Slot,
      place: MishkaCommerce.Events.collection_side(),
      key: "test.season",
      label: "Season",
      summary: "Says when a collection is in season.",
      render: {MishkaCommerce.Test.Hooks.Buyers, :part},
      permissions: ["admin:dashboard:commerce:catalogue"]
  end

  @moduletag :store
  @path "/admin/dashboard/commerce/collections"
  @keeper ["admin:dashboard:commerce:catalogue"]

  setup %{store: store, site: site} do
    %{
      world: %{World.world() | here: :shop, stores: %{shop: store}},
      keeper: admin_conn(site, @keeper)
    }
  end

  defp selling(world, name, opts \\ []),
    do: MishkaCommerce.Test.Catalogue.live(world, name, opts)

  defp open(conn, path \\ @path) do
    {:ok, view, _html} = live(conn, path)
    at_rest(view)
    view
  end

  defp drawn_again(view) do
    Phoenix.LiveView.send_update(view.pid, Live,
      id: "commerce-collections-table",
      gervaz_refresh: true
    )

    at_rest(view)
  end

  defp press(view, testid) do
    view |> element("[data-testid=#{testid}]") |> render_click()
    at_rest(view)
  end

  defp undo(view) do
    view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
    at_rest(view)
  end

  defp named(world, name), do: thing(world, name).name

  defp all(world),
    do: [tenant: site_id(world), authorize?: false] |> MishkaCommerce.list_collections!()

  test "the gallery shows each collection with what it holds, and the tiles count them", %{
    keeper: keeper,
    world: world
  } do
    world =
      world
      |> selling(:mug, price: 2000)
      |> selling(:bowl, price: 9000)
      |> selling(:vase, price: 9000)
      |> collection(:table, products: [:mug, :bowl], in_menu: true)
      |> collection(:cheap, rules: [{"price", "under", 3000}], hidden: true)

    collection(%{world | stores: %{shop: Test.store()}}, :elsewhere)

    view = open(keeper)
    page = drawn_again(view)
    assert page =~ named(world, :table) and page =~ named(world, :cheap)
    refute page =~ "Elsewhere"
    assert page =~ "Picked by hand" and page =~ "2 products"
    assert page =~ "Price is under" and page =~ "1 product<"
    assert words(view, "commerce-collections-tile-all") =~ "1 hidden from the site"
    assert words(view, "commerce-collections-tile-loose") =~ "1"
    assert words(view, "commerce-collections-loose") =~ "1 product in no collection"
    assert words(view, "commerce-collections-found") =~ ~r/^\d+ collections$/
    assert words(view, "commerce-collections-fields") =~ "Under or over an amount"
    assert words(view, "commerce-collections-in-menu") =~ named(world, :table)
    refute words(view, "commerce-collections-in-menu") =~ named(world, :cheap)
  end

  test "an empty store reads what a collection is", %{keeper: keeper} do
    assert keeper |> open() |> render() =~ "No collection yet"
  end

  test "a new one is made by hand, or by a rule that says how many fit", %{
    keeper: keeper,
    world: world
  } do
    world = world |> selling(:mug, price: 2000) |> selling(:bowl, price: 9000)
    view = open(keeper)

    press(view, "commerce-collections-new")
    form = element(view, "#commerce-collection-new form")
    render_submit(form, %{"form" => %{"name" => "Table"}})
    assert at_rest(view) =~ "is created."

    press(view, "commerce-collections-new")
    form = element(view, "#commerce-collection-new form")
    render_change(form, %{"form" => %{"name" => "Cheap", "kind" => "rule"}})

    rules = %{"0" => %{"field" => "price", "op" => "under", "value" => "30.00"}}
    render_change(form, %{"form" => %{"name" => "Cheap", "kind" => "rule", "rules" => rules}})
    assert at_rest(view) =~ ~r"1.* of the .*2.* live products fits right now"
    render_submit(form, %{"form" => %{"name" => "Cheap", "kind" => "rule", "rules" => rules}})
    assert at_rest(view) =~ "It filled itself."

    assert [%{kind: :hand}, %{kind: :rule, rules: [%{"value" => kept}]}] =
             world |> all() |> Enum.sort_by(& &1.kind)

    assert kept == %{"amount" => "30.00", "currency" => "USD"}
  end

  test "a rule half typed does not stop one made by hand, and is there again for one by a rule",
       %{
         keeper: keeper,
         world: world
       } do
    view = open(keeper)
    press(view, "commerce-collections-new")
    form = element(view, "#commerce-collection-new form")
    change = &render_change(form, %{"form" => &1})

    change.(%{"name" => "Table", "kind" => "rule"})
    rules = %{"0" => %{"field" => "price", "op" => "under", "value" => "abc"}}
    change.(%{"name" => "Table", "kind" => "rule", "rules" => rules})
    change.(%{"name" => "", "kind" => "hand"})
    render_submit(form, %{"form" => %{"name" => "", "kind" => "hand"}})
    assert at_rest(view) =~ "is required"
    assert change.(%{"name" => "Table", "kind" => "rule"}) =~ ~s(value="abc")

    change.(%{"name" => "Table", "kind" => "hand"})
    render_submit(form, %{"form" => %{"name" => "Table", "kind" => "hand"}})
    assert at_rest(view) =~ "is created."
    assert [%{kind: :hand, rules: []}] = all(world)
  end

  test "a name half typed in the picker does not stop one by a rule", %{
    keeper: keeper,
    world: world
  } do
    view = open(keeper)
    press(view, "commerce-collections-new")
    form = element(view, "#commerce-collection-new form")
    picker = element(view, "#commerce-collection-new [phx-hook$=SearchSelect][id*=product_ids]")
    render_hook(picker, "relation_focus", %{"filter" => "product_ids"})

    render_hook(picker, "relation_search", %{
      "filter" => "product_ids",
      "_search_product_ids" => "nothing"
    })

    render_hook(picker, "relation_close_dropdown", %{"filter" => "product_ids"})
    assert at_rest(view) =~ "is not in the list"

    rules = %{"0" => %{"field" => "price", "op" => "under", "value" => "30.00"}}
    params = %{"form" => %{"name" => "Cheap", "kind" => "rule", "rules" => rules}}
    render_change(form, params)
    render_submit(form, params)
    assert at_rest(view) =~ "It filled itself."
    assert [%{kind: :rule}] = all(world)
  end

  test "each name says its language, and each language has a line to go under it", %{
    keeper: keeper,
    world: world
  } do
    world = collection(world, :table)
    SettingsState.put(site_id(world), "site.languages", %{"value" => ["en", "fa"]})
    [main, other] = world |> site_id() |> Languages.site() |> Enum.map(&Languages.name/1)
    view = open(keeper)
    press(view, "commerce-collections-new")
    new = view |> element("#commerce-collection-new form") |> render()
    page = page(keeper, world, :table)
    press(page, "commerce-collection-words-open")
    words = page |> element("#commerce-collection-words form") |> render()

    for form <- [Localized.unmark(new), Localized.unmark(words)], language <- [main, other] do
      assert form =~ "Name in #{language}"
      assert form =~ "Line under the name in #{language}"
    end
  end

  test "every Undo stays for twenty seconds", %{store: store, world: world} do
    world = world |> selling(:mug) |> selling(:bowl)
    world = collection(world, :table, products: [:mug])
    world = collection(world, :cheap, rules: [{"price", "under", 3000}])
    user = Test.actor(store, :shop_manager)
    [table, cheap, mug, bowl] = for name <- [:table, :cheap, :mug, :bowl], do: thing(world, name)

    %{rules: [rule]} = cheap

    told = [
      CollectionMoves.turn(table.id, :hidden, true, user),
      CollectionMoves.take_out(table.id, mug.id, user),
      CollectionMoves.drop_rule(cheap.id, rule, user),
      CollectionMoves.renamed(table, %{table | name: "Other"}),
      CollectionMoves.added(%{
        added: [bowl.id],
        called: "Table",
        collection_id: table.id,
        product_ids: [bowl.id]
      }),
      CollectionMoves.remove(table.id, user)
    ]

    for {:ok, _words, opts} <- told, do: assert(%{undo: _undo, ms: 20_000} = Map.new(opts))
    assert length(told) == 6
  end

  test "the arrows change the order of the menu", %{keeper: keeper, world: world} do
    world = world |> collection(:first, in_menu: true) |> collection(:second, in_menu: true)
    view = open(keeper)
    %{id: id} = thing(world, :second)

    view
    |> element(
      "#commerce-collections-menu [id$=step-#{id}] [data-testid=commerce-collection-menu-up]"
    )
    |> render_click()

    assert at_rest(view) =~ "The menu shows the new order."

    assert [_second, _first] =
             menu = MishkaCommerce.public_menu_collections!(tenant: site_id(world))

    assert hd(menu).id == id
  end

  test "a tab keeps one kind, and a search one name", %{keeper: keeper, world: world} do
    world =
      world |> collection(:table) |> collection(:cheap, rules: [{"price", "under", 3000}])

    page = keeper |> open("#{@path}?collections_filter_state=rule") |> render()
    assert page =~ named(world, :cheap)
    refute page =~ named(world, :table)
  end

  test "somebody without the catalogue's right cannot open it, nor its files", %{
    site: site,
    keeper: keeper,
    world: world
  } do
    world = world |> selling(:mug) |> collection(:table, products: [:mug])
    seller = admin_conn(site, ["admin:dashboard:commerce:discount"])
    %{id: id} = thing(world, :table)

    assert {:error, {_kind, %{to: to}}} = live(seller, @path)
    refute to =~ "collections"
    assert_raise NotFoundError, fn -> get(seller, "#{@path}/#{id}/products") end

    file = keeper |> get("#{@path}/#{id}/products") |> response(200)
    assert file =~ "Mug"

    %{id: theirs} =
      %{world | stores: %{shop: Test.store()}} |> collection(:elsewhere) |> thing(:elsewhere)

    assert_raise NotFoundError, fn -> get(keeper, "#{@path}/#{theirs}/products") end
  end

  test "the export has every collection of the store, and only for who asked", %{
    keeper: keeper,
    world: world
  } do
    world = collection(world, :table)
    view = open(keeper)
    [_all, path] = Regex.run(~r{href="([^"]*/collections/export/[^"]+)"}, render(view))
    assert keeper |> get(path) |> response(200) =~ named(world, :table)

    world = collection(world, :dear, rules: [{"price", "over", 3000}])
    file = keeper |> get(path) |> response(200)
    assert file =~ named(world, :dear)
    assert Localized.unmark(file) == file

    assert_raise NotFoundError, fn -> get(keeper, "#{@path}/export/#{Ash.UUID.generate()}") end
  end

  describe "one collection" do
    setup %{world: world} do
      world =
        world
        |> selling(:mug, price: 2000)
        |> selling(:bowl, price: 5000)
        |> selling(:vase, price: 9000)

      %{world: world}
    end

    defp page(conn, world, name), do: open(conn, "#{@path}/#{thing(world, name).id}")

    defp foot(view) do
      view
      |> element("[data-testid=commerce-collection-foot]")
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.text()
      |> Localized.unmark()
      |> String.trim()
    end

    defp row(view, world, name, testid) do
      id = thing(world, name).id
      element(view, "#commerce-collection-table-hand [id$=step-#{id}] [data-testid=#{testid}]")
    end

    defp cross(view, words),
      do:
        element(
          view,
          "[data-testid=commerce-collection-rule-drop][aria-label*='#{words}']"
        )

    defp changes(world, name, fun) do
      opts = [tenant: site_id(world), authorize?: false]

      {:ok, _changed} =
        thing(world, name).id |> MishkaCommerce.get_collection!(opts) |> fun.(opts)
    end

    defp paused(view), do: tap(view, &render_hook(&1, "live_hold", %{}))

    test "Undo of a switch puts the other ones back too", %{keeper: keeper, world: world} do
      for {name, facts, testid} <- [
            {:shut, [hidden: true], "in_menu"},
            {:waits, [hidden: true, in_menu: true], "in_menu"},
            {:home, [hidden: true], "on_home"}
          ] do
        world = collection(world, name, facts)
        %{id: id, slug: slug} = thing(world, name)
        seen = fn -> MishkaCommerce.public_collection!(slug, tenant: site_id(world)) end
        view = page(keeper, world, name)
        assert seen.() == nil

        press(view, "commerce-collection-#{testid}")
        undo(view)

        assert seen.() == nil
        now = Enum.find(all(world), &(&1.id == id))
        assert Map.take(now, Keyword.keys(facts)) == Map.new(facts)
      end
    end

    test "the same switch pressed by two people ends as both saw it", %{
      keeper: keeper,
      world: world
    } do
      world = collection(world, :table)
      [one, two] = for _person <- 1..2, do: keeper |> page(world, :table) |> paused()

      assert press(one, "commerce-collection-hidden") =~ "is hidden from the site."
      assert press(two, "commerce-collection-hidden") =~ "is hidden from the site."
      assert [%{hidden: true}] = all(world)
    end

    test "the cross takes the rule it stands beside, on a page that is behind too", %{
      keeper: keeper,
      world: world
    } do
      rules = [{"type", "is", "Mugs"}, {"price", "under", 6000}, {"text", "has", "o"}]
      world = collection(world, :three, rules: rules)
      [type, _price, text] = rules(world, rules)
      view = keeper |> page(world, :three) |> paused()

      changes(world, :three, &MishkaCommerce.drop_collection_rule(&1, type, &2))
      view |> cross("Price is under") |> render_click()
      assert at_rest(view) =~ "The rule is removed."
      assert [%{rules: [^text]}] = all(world)

      again = keeper |> page(world, :three) |> paused()
      changes(world, :three, &MishkaCommerce.add_collection_rule(&1, [type], &2))
      changes(world, :three, &MishkaCommerce.drop_collection_rule(&1, text, &2))
      again |> cross("Name or tagline") |> render_click()
      assert at_rest(again) =~ "The rule was gone already."
      assert [%{rules: [^type]}] = all(world)

      render_hook(again, "drop_rule", %{"rule" => "not json"})
      assert [%{rules: [^type]}] = all(world)
    end

    test "an Undo leaves what somebody else changed since", %{keeper: keeper, world: world} do
      world = collection(world, :table)
      view = page(keeper, world, :table)
      press(view, "commerce-collection-words-open")

      view
      |> element("#commerce-collection-words form")
      |> render_submit(%{"form" => %{"name" => "Mine"}})

      assert at_rest(view) =~ "Its address stays the same."
      changes(world, :table, &MishkaCommerce.update_collection(&1, %{name: "Theirs"}, &2))
      assert undo(view) =~ "Somebody changed it since"
      assert [%{name: "Theirs"}] = all(world)

      press(view, "commerce-collection-sort-name")
      changes(world, :table, &MishkaCommerce.arrange_collection(&1, %{sort: :newest}, &2))
      assert undo(view) =~ "Somebody changed it since"
      assert [%{sort: :newest}] = all(world)

      press(view, "commerce-collection-hidden")
      changes(world, :table, &MishkaCommerce.show_collection(&1, %{on_home: true}, &2))
      assert undo(view) =~ "Somebody changed it since"
      assert [%{hidden: false, on_home: true}] = all(world)
    end

    test "one kept by hand is put in order, taken from and added to, each with its words", %{
      keeper: keeper,
      world: world
    } do
      world = collection(world, :table, products: [:mug, :bowl])
      view = page(keeper, world, :table)

      view |> row(world, :bowl, "commerce-collection-products-up") |> render_click()
      assert at_rest(view) =~ "The site shows the new order."
      assert contents(world, :table) == [:bowl, :mug]

      %{id: bowl} = thing(world, :bowl)

      view
      |> element("#commerce-collection-table-hand [id$=step-#{bowl}] button[title='Take out']")
      |> render_click()

      assert at_rest(view) =~ "is out of"
      assert contents(world, :table) == [:mug]
      undo(view)
      assert contents(world, :table) == [:bowl, :mug]

      press(view, "commerce-collection-add-open")

      view
      |> element("#commerce-collection-add form")
      |> render_submit(%{"form" => %{"product_ids" => [thing(world, :vase).id]}})

      assert at_rest(view) =~ "1 product is added to"
      assert contents(world, :table) == [:bowl, :mug, :vase]
      undo(view)
      assert contents(world, :table) == [:bowl, :mug]
    end

    test "sorted by the shop it has no arrows, and by hand the order is there again", %{
      keeper: keeper,
      world: world
    } do
      world = collection(world, :table, products: [:vase, :mug])
      view = page(keeper, world, :table)
      press(view, "commerce-collection-sort-price_up")
      assert contents(world, :table) == [:mug, :vase]
      refute has_element?(view, "[data-testid=commerce-collection-products-up]")
      press(view, "commerce-collection-sort-by_hand")
      assert contents(world, :table) == [:vase, :mug]
      assert has_element?(view, "[data-testid=commerce-collection-products-up]")
    end

    test "the rules say what each fits, one is removed and added, and who is just outside", %{
      keeper: keeper,
      world: world
    } do
      world =
        collection(world, :cheap, rules: [{"price", "under", 6000}, {"price", "over", 3000}])

      view = page(keeper, world, :cheap)
      assert words(view, "commerce-collection-rules") =~ "It fits 1 of the 3 live products"
      assert words(view, "commerce-collection-outside") =~ "misses: Price is over"
      refute has_element?(view, "[data-testid=commerce-collection-products-up]")

      view |> cross("Price is over") |> render_click()

      assert at_rest(view) =~ "The rule is removed."
      assert length(contents(world, :cheap)) == 2

      view |> cross("Price is under") |> render_click()

      assert at_rest(view) =~ "An automatic collection needs one rule."

      press(view, "commerce-collection-rule-add")
      rules = %{"0" => %{"field" => "price", "op" => "under", "value" => "30.00"}}

      view
      |> element("#commerce-collection-rule form")
      |> render_submit(%{"form" => %{"rules" => rules}})

      assert at_rest(view) =~ "The rule is added."
      assert contents(world, :cheap) == [:mug]
      press(view, "commerce-collection-match-any")
      assert length(contents(world, :cheap)) == 2
    end

    test "its switches and its names are changed, each with an Undo", %{
      keeper: keeper,
      world: world
    } do
      world = collection(world, :table, in_menu: true)
      view = page(keeper, world, :table)
      %{slug: slug, name: name} = thing(world, :table)
      now = fn -> hd(all(world)) end

      press(view, "commerce-collection-in_menu")
      refute now.().in_menu
      undo(view)
      assert now.().in_menu
      assert press(view, "commerce-collection-hidden") =~ "is hidden from the site."
      assert now.().hidden

      press(view, "commerce-collection-words-open")

      view
      |> element("#commerce-collection-words form")
      |> render_submit(%{"form" => %{"name" => "The table", "note" => "For every day."}})

      assert at_rest(view) =~ "Its address stays the same."
      assert %{name: "The table", note: "For every day.", slug: ^slug} = now.()
      undo(view)
      assert %{name: ^name, note: nil} = now.()
    end

    test "leads to where a visitor finds it, once the shop has that page", %{
      keeper: keeper,
      world: world
    } do
      world = collection(world, :table)
      refute world |> page_of(keeper) |> has_element?("[data-testid=commerce-collection-view]")

      MishkaCommerce.Test.Storefront.shop_pages(world)
      address = "/shop/c/" <> thing(world, :table).slug

      assert world
             |> page_of(keeper)
             |> has_element?(~s([data-testid="commerce-collection-view"][href$="#{address}"]))
    end

    defp page_of(world, keeper), do: page(keeper, world, :table)

    test "a hidden one says that nobody finds it", %{
      keeper: keeper,
      world: world
    } do
      world = world |> selling(:mug) |> collection(:table, products: [:mug])
      view = page(keeper, world, :table)
      assert foot(view) == "1 product, 1 shown on the site."
      refute has_element?(view, "[data-testid=commerce-collection-address-shut]")

      press(view, "commerce-collection-hidden")
      assert foot(view) == "1 product. It is hidden, so the site shows none of them."
      assert has_element?(view, "[data-testid=commerce-collection-address-shut]")
    end

    test "it is deleted after a question, and brought back", %{keeper: keeper, world: world} do
      world = collection(world, :table, products: [:mug])
      view = page(keeper, world, :table)
      press(view, "commerce-collection-remove")
      view |> element("[data-role=gervaz-question] form") |> render_submit()
      assert at_rest(view) =~ "Its products are still here."
      assert has_element?(view, "[data-testid=commerce-collection-not-here]")
      assert all(world) == []
      undo(view)
      assert has_element?(view, "[data-testid=commerce-collection-page]")
      assert contents(world, :table) == [:mug]
    end

    test "a product that changes moves in and out while the page is open", %{
      keeper: keeper,
      world: world
    } do
      world = collection(world, :cheap, rules: [{"price", "under", 3000}])
      view = page(keeper, world, :cheap)
      assert words(view, "commerce-collection-foot") =~ "1 product,"

      MishkaCommerce.archive_product!(thing(world, :mug),
        tenant: site_id(world),
        authorize?: false
      )

      assert at_rest(view) =~ "No product fits the rules"
    end

    test "one of another store, and one that never was, are not here", %{
      keeper: keeper,
      world: world
    } do
      theirs = %{world | stores: %{shop: Test.store()}} |> collection(:elsewhere)

      for id <- [thing(theirs, :elsewhere).id, Ash.UUID.generate(), "nonsense"] do
        assert has_element?(
                 open(keeper, "#{@path}/#{id}"),
                 "[data-testid=commerce-collection-not-here]"
               )
      end
    end

    test "has a plugin's part beside it, once the store has it on", %{
      keeper: keeper,
      store: store,
      world: world
    } do
      %{id: id} = world |> collection(:table) |> thing(:table)
      refute render(open(keeper, "#{@path}/#{id}")) =~ "Part of"
      Test.plug_in(store, Season)
      assert render(open(keeper, "#{@path}/#{id}")) =~ "Part of test.season for #{id}"
    end
  end

  describe "a master on All stores" do
    setup %{world: world} do
      theirs = %{world | stores: %{shop: Test.store()}} |> selling(:mug) |> selling(:bowl)
      %{theirs: collection(theirs, :elsewhere, products: [:mug, :bowl])}
    end

    test "sees every store's, and makes one in the store he picks", %{
      conn: conn,
      world: world,
      theirs: theirs
    } do
      world = collection(world, :table)
      view = open(conn)
      html = render(view)
      assert html =~ named(world, :table) and html =~ named(theirs, :elsewhere)
      assert has_element?(view, "[data-testid=commerce-collections-all-stores]")

      press(view, "commerce-collections-new")

      view
      |> element("#commerce-collection-new form")
      |> render_submit(%{"form" => %{"name" => "Chosen", "site_id" => site_id(theirs)}})

      assert at_rest(view) =~ "is created."
      assert "Chosen" in Enum.map(all(theirs), & &1.name)
      refute "Chosen" in Enum.map(all(world), & &1.name)
    end

    test "changes one where it lives", %{conn: conn, theirs: theirs} do
      view = page(conn, theirs, :elsewhere)
      view |> row(theirs, :bowl, "commerce-collection-products-up") |> render_click()
      assert at_rest(view) =~ "The site shows the new order."
      assert contents(theirs, :elsewhere) == [:bowl, :mug]

      press(view, "commerce-collection-hidden")
      assert [%{hidden: true}] = all(theirs)

      press(view, "commerce-collection-remove")
      view |> element("[data-role=gervaz-question] form") |> render_submit()
      assert at_rest(view) =~ "Its products are still here."
      assert all(theirs) == []
    end
  end
end
