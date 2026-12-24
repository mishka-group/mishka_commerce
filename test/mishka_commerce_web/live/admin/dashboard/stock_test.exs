# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.StockTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import Ecto.Query, only: [from: 2]
  import MishkaCommerce.Test.Stock

  alias MishkaCmsCore.Runtime.Media
  alias MishkaCommerce.{Repo, Settings, Test}
  alias MishkaCommerce.Test.{Catalogue, World}
  alias MishkaCommerce.Test.Hooks.{StockFilter, StockPlaces}
  alias MishkaCommerceWeb.Parts.Stock.{Change, Words}

  @moduletag :store
  @path "/admin/dashboard/commerce/stock"
  @keeper ["admin:dashboard:commerce:stock"]
  @catalogue ["admin:dashboard:commerce:catalogue"]

  setup %{store: store}, do: %{world: %{World.world() | here: :here, stores: %{here: store}}}

  defp list(conn) do
    {:ok, view, _html} = live(conn, @path)
    at_rest(view)
    view
  end

  defp filter(view, values) do
    view |> element("#commerce-stock form[phx-change=filter]") |> render_change(values)
    at_rest(view)
  end

  defp click(view, testid) do
    view |> element("[data-testid=#{testid}]") |> render_click()
    at_rest(view)
  end

  defp submit(view, window, values) do
    at_rest(view)
    view |> element("##{window} form") |> render_change(%{"form" => values})
    view |> element("##{window} form") |> render_submit(%{"form" => values})
    at_rest(view)
  end

  defp pick(view, id) do
    view
    |> element("#commerce-stock-batch [phx-hook$=SearchSelect][id*=variant_ids]")
    |> render_hook("relation_toggle", %{"filter" => "variant_ids", "id" => id, "label" => "It"})

    at_rest(view)
  end

  defp open(view, id) do
    send(view.pid, {:row_action, "stock_change", %{"id" => id}})
    at_rest(view)
  end

  defp undo(view) do
    view |> element("[phx-click=gervaz_toast_undo]") |> render_click()
    at_rest(view)
  end

  defp sells(world, name, called, facts \\ []) do
    texts = [%{language: Catalogue.main(world), name: called}]
    Catalogue.live(world, name, [{:texts, texts} | facts])
  end

  defp mugs(world, units \\ 12) do
    world |> sells(:mug, "Moss Mug") |> stocked(:mug, units)
  end

  test "a name in Arabic and a size beside it each keep their own direction" do
    shelf = %{name: "قهوة", sku: "QHW-250", option_values: %{"1" => "Filter", "2" => "250 g"}}
    apart = for part <- ["قهوة", "Filter", "250 g"], do: "\u2068#{part}\u2069"

    assert for(part <- apart, do: Words.variant(shelf) =~ part) == [true, true, true]
    assert Words.options(shelf) =~ "\u2068250 g\u2069"
    assert Change.variant_label(shelf) =~ "\u2068QHW-250\u2069"
    assert Words.options(%{shelf | option_values: %{}}) == nil
  end

  describe "who sees what" do
    test "the keeper of a store sees its own variants, and no store column", %{
      site: site,
      world: world
    } do
      mugs(world)
      World.world() |> World.store(:other) |> sells(:bowl, "Foreign Bowl")
      view = list(admin_conn(site, @keeper))
      html = render(view)

      assert html =~ "Moss Mug"
      refute html =~ "Foreign Bowl"
      refute has_element?(view, "[data-role=column-title]", "Store")
      assert words(view, "commerce-stock-tile-to-sell") =~ "12"
      assert words(view, "commerce-stock-tile-sold-out") =~ "0"
    end

    test "a master on All stores sees every store's", %{conn: conn, world: world} do
      mugs(world)
      World.world() |> World.store(:other) |> sells(:bowl, "Foreign Bowl")
      view = list(conn)
      html = render(view)

      assert html =~ "Moss Mug"
      assert html =~ "Foreign Bowl"
      assert has_element?(view, "[data-testid=commerce-stock-all]")
      assert has_element?(view, "[data-testid=commerce-stock-rule-low]")
      assert html =~ "Each store has its own. Open one store to change it."
    end

    test "whoever keeps the catalogue alone sees the numbers and changes none", %{
      site: site,
      world: world
    } do
      world = mugs(world)
      %{id: id} = shelf(world, :mug)
      view = list(admin_conn(site, @catalogue))
      assert render(view) =~ "Moss Mug"

      for testid <- ~w(count expect low move-open place-add) do
        refute has_element?(view, "[data-testid=commerce-stock-#{testid}]"), testid
      end

      refute has_element?(view, "#commerce-stock-change")
      render_hook(view, "stock_low", %{"id" => id})
      render_hook(view, "stock_move", %{})
      send(view.pid, {:row_action, "batch_receive", %{"id" => id}})
      render_hook(view, "stock_rule", %{"rule" => "low"})
      at_rest(view)

      assert_stock(world, :mug, to_sell: 12)
      assert Settings.get("commerce.stock.low_email", site.id)
    end

    test "somebody with neither cannot open it", %{site: site} do
      assert {:error, {kind, %{to: to}}} =
               live(admin_conn(site, ["admin:dashboard:commerce:order"]), @path)

      assert kind in [:redirect, :live_redirect]
      refute to =~ "stock"
    end

    test "only whoever keeps the catalogue sees what the stock cost", %{site: site, world: world} do
      world =
        world
        |> sells(:mug, "Moss Mug", variants: [%{price: 2000, cost: 777}])
        |> stocked(:mug, 2)

      %{id: id} = shelf(world, :mug)

      keeper = list(admin_conn(site, @keeper))
      html = render_hook(keeper, "stock_open", %{"id" => id})
      refute has_element?(keeper, "[data-testid=commerce-stock-tile-worth]")
      refute html =~ "7.77"
      refute has_element?(keeper, "[data-testid=commerce-stock-variant-product]")

      both = list(admin_conn(site, @keeper ++ @catalogue))
      assert words(both, "commerce-stock-tile-worth") =~ "15.54"
      assert render_hook(both, "stock_open", %{"id" => id}) =~ "7.77"
      link = "/admin/dashboard/commerce/products/#{shelf(world, :mug).product_id}"
      assert has_element?(both, "[data-testid=commerce-stock-variant-product][href*='#{link}']")

      rule = "a[href$='#{link}/edit?at=sold_out'][data-testid=commerce-stock-sold-out-change]"
      assert has_element?(both, rule)
      refute has_element?(keeper, "[data-testid=commerce-stock-sold-out-change]")
    end
  end

  describe "a variant" do
    test "its stock is changed in the window, and one press takes it back", %{
      site: site,
      world: world
    } do
      world = mugs(world)
      view = list(admin_conn(site, @keeper))
      open(view, shelf(world, :mug).id)

      assert has_element?(view, "#commerce-stock-change input[name='form[units]']")
      assert has_element?(view, "#commerce-stock-change", "to sell now")

      html =
        submit(view, "commerce-stock-change", %{
          "way" => "take",
          "units" => "2",
          "kind" => "damaged",
          "note" => "Cracked"
        })

      assert unmarked(html) =~ "Moss Mug: now 10 to sell."
      assert_stock(world, :mug, to_sell: 10)
      assert html =~ "Cracked"

      undo(view)
      assert_stock(world, :mug, to_sell: 12)
      assert_adds_up(world)
    end

    test "a number is read as people type it, and a wrong one says what to type", %{
      site: site,
      world: world
    } do
      world = mugs(world)
      view = list(admin_conn(site, @keeper))
      open(view, shelf(world, :mug).id)

      for typed <- ["1.5", "100,000", "a dozen"] do
        html = submit(view, "commerce-stock-change", %{"way" => "add", "units" => typed})
        assert unmarked(html) =~ "Type a whole number from 0 to 99,999."
        assert has_element?(view, "#commerce-stock-change input[type=text][value='#{typed}']")
      end

      submit(view, "commerce-stock-change", %{"way" => "add", "units" => "١٬٢٥٠"})
      assert_stock(world, :mug, to_sell: 1_262)
    end

    test "what comes out is said before it is saved, and never for a change that is refused", %{
      site: site,
      world: world
    } do
      world = mugs(world)
      {:ok, _hold} = hold(world, :ana, mug: 2)
      view = list(admin_conn(site, @keeper))
      open(view, shelf(world, :mug).id)
      assert unmarked(render(view)) =~ "10 to sell now, 2 more held by open orders"

      for {way, units, after?} <- [
            {"add", "1,000", "1,010"},
            {"take", "4", "6"},
            {"set", "7", "7"},
            {"take", "11", nil},
            {"add", "99,999", nil}
          ] do
        view
        |> element("#commerce-stock-change form")
        |> render_change(%{"form" => %{"way" => way, "units" => units}})

        said = view |> at_rest() |> unmarked()
        assert {way, units, said =~ "After this:"} == {way, units, is_binary(after?)}
        if after?, do: assert(said =~ "After this: #{after?} to sell.")
      end
    end

    test "a count of one place leaves what is in the others", %{site: site, world: world} do
      world = world |> mugs(3) |> place(:room)
      room = World.thing(world, :room).id
      {:ok, _moved} = move(world, 2, room)
      view = list(admin_conn(site, @keeper))
      open(view, shelf(world, :mug).id)
      assert unmarked(render(view)) =~ "Storeroom · 2 of it here"

      counted = %{"way" => "set", "units" => "1", "kind" => "counted", "location_id" => room}

      view |> element("#commerce-stock-change form") |> render_change(%{"form" => counted})
      assert view |> at_rest() |> unmarked() =~ "After this: 2 to sell."
      submit(view, "commerce-stock-change", counted)

      assert_stock(world, :mug, to_sell: 2)
      assert_adds_up(world)
    end

    defp move(world, units, to) do
      opts = [tenant: World.site_id(world), authorize?: false]
      MishkaCommerce.move_stock(shelf(world, :mug), shop(world).id, to, units, opts)
    end

    test "a counted number of one place is refused once units were carried away from it", %{
      site: site,
      world: world
    } do
      world = world |> mugs(6) |> place(:room)
      room = World.thing(world, :room).id
      {:ok, _moved} = move(world, 4, room)
      view = list(admin_conn(site, @keeper))
      open(view, shelf(world, :mug).id)

      MishkaCommerce.move_stock!(shelf(world, :mug), room, shop(world).id, 3,
        tenant: World.site_id(world),
        authorize?: false
      )

      counted = %{"way" => "set", "units" => "2", "kind" => "counted", "location_id" => room}
      assert unmarked(submit(view, "commerce-stock-change", counted)) =~ "it is 1 now"
      assert_stock(world, :mug, to_sell: 6)
    end

    test "a count says what it is of", %{site: site, world: world} do
      world = world |> mugs(3) |> place(:room)
      view = list(admin_conn(site, @keeper))
      open(view, shelf(world, :mug).id)
      form = element(view, "#commerce-stock-change form")
      render_change(form, %{"form" => %{"way" => "add"}})
      refute at_rest(view) =~ "Units on the shelf to sell"
      render_change(form, %{"form" => %{"way" => "set"}})
      assert at_rest(view) =~ "Units on the shelf to sell, in all places together."
      room = World.thing(world, :room).id
      render_change(form, %{"form" => %{"way" => "set", "location_id" => room}})
      refute at_rest(view) =~ "in all places together"
    end

    test "says when it is sold out by a change, and when buyers can order it again", %{
      site: site,
      world: world
    } do
      world = mugs(world, 2)
      view = list(admin_conn(site, @keeper))

      for {values, words} <- [
            {%{"way" => "take", "units" => "2"}, "now 0 to sell. It shows as sold out."},
            {%{"way" => "add", "units" => "3"}, "now 3 to sell. Buyers can order it again."}
          ] do
        open(view, shelf(world, :mug).id)
        assert unmarked(submit(view, "commerce-stock-change", values)) =~ words
      end
    end

    test "to move is told with what is in the place it leaves", %{site: site, world: world} do
      world = world |> mugs(9) |> place(:room)
      room = World.thing(world, :room)
      {:ok, _moved} = move(world, 2, room.id)

      state = %{current_user: %{site_id: site.id}, form: %{source: from(room.id)}}
      [mug] = MishkaCommerce.Stock.Shelf |> Change.variants_there(state) |> read(world)
      assert unmarked(Change.there_label(mug)) =~ "2 here"
    end

    defp from(id),
      do:
        AshPhoenix.Form.for_create(MishkaCommerce.Stock.MoveForm, :move,
          params: %{"from_id" => id},
          authorize?: false
        )

    defp read(query, world),
      do: Ash.read!(query, tenant: World.site_id(world), authorize?: false)

    test "a counted number that is no longer the one seen is refused", %{site: site, world: world} do
      world = mugs(world)
      view = list(admin_conn(site, @keeper))
      open(view, shelf(world, :mug).id)
      {:ok, _hold} = hold(world, :ana, mug: 1)

      html =
        submit(view, "commerce-stock-change", %{
          "way" => "set",
          "units" => "5",
          "kind" => "counted"
        })

      assert unmarked(html) =~ "it is 11 now. Count it again."
      assert_stock(world, :mug, on_shelf: 12, held: 1)
    end

    test "the number it is low from is set from its row", %{site: site, world: world} do
      world = mugs(world, 5)
      view = list(admin_conn(site, @keeper))
      click(view, "commerce-stock-low")
      html = submit(view, "commerce-stock-low-from", %{"low_from" => "9"})

      assert unmarked(html) =~ "Moss Mug counts as low from 9 now."
      assert %{low_from: 9, state: :low} = shelf(world, :mug)
    end

    test "a master changes any store's from All stores, in the store it belongs to", %{conn: conn} do
      world = World.world() |> World.store(:other) |> sells(:bowl, "Foreign Bowl")
      %{id: id} = shelf(world, :bowl)
      name = MishkaCommerceWeb.Shared.StoreName.of(World.site_id(world))
      view = list(conn)
      open(view, id)
      assert has_element?(view, "#commerce-stock-change", name)

      submit(view, "commerce-stock-change", %{"way" => "add", "units" => "6", "kind" => "counted"})

      assert_stock(world, :bowl, to_sell: 6)

      render_hook(view, "stock_low", %{"id" => id})
      at_rest(view)
      assert has_element?(view, "#commerce-stock-low-from", name)
      submit(view, "commerce-stock-low-from", %{"low_from" => "9"})
      assert %{low_from: 9} = shelf(world, :bowl)

      click(view, "commerce-stock-expect")

      view
      |> element("#commerce-stock-batch form")
      |> render_change(%{"form" => %{"site_id" => World.site_id(world)}})

      pick(view, id)

      submit(view, "commerce-stock-batch", %{
        "name" => "Firing",
        "site_id" => World.site_id(world),
        "arrives_in" => "3",
        "units_of" => %{id => "12"}
      })

      assert_stock(world, :bowl, coming: 12)
    end

    test "a variant of another store is not opened", %{site: site} do
      other = World.world() |> World.store(:other) |> sells(:bowl, "Foreign Bowl")
      %{id: id} = shelf(other, :bowl)
      view = list(admin_conn(site, @keeper))

      refute render_hook(view, "stock_open", %{"id" => id}) =~ "Foreign Bowl"
      refute render_hook(view, "stock_open", %{"id" => "no id"}) =~ "Foreign Bowl"
      refute render_hook(view, "stock_low", %{"id" => id}) =~ "Foreign Bowl"
      assert at_rest(view) =~ "It is not here any more."
    end
  end

  describe "the words of the page" do
    test "a ready view with nothing in it is not offered", %{site: site, world: world} do
      world = mugs(world)
      view = list(admin_conn(site, @keeper))
      refute words(view, "commerce-stock-page") =~ "Held by orders, runs out soonest"
      {:ok, _hold} = hold(world, :ana, mug: 2)
      at_rest(view)
      assert has_element?(view, "[data-testid=commerce-stock-view]", "Held by orders")
      refute has_element?(view, "[data-testid=commerce-stock-view]", "Buyers wait for it")
    end

    test "an empty tab and a search that finds nothing name what was looked for", %{
      site: site,
      world: world
    } do
      mugs(world)
      view = list(admin_conn(site, @keeper))
      assert filter(view, %{"tab" => "sold_out"}) =~ "Nothing is sold out"
      assert filter(view, %{"tab" => "low"}) =~ "No variant is in this state right now."

      assert unmarked(filter(view, %{"tab" => "", "q" => "teapot"})) =~
               "Nothing fits &quot;teapot&quot;"

      view
      |> element("[data-testid=commerce-stock-clear]", "Show every variant")
      |> render_click()

      assert at_rest(view) =~ "Moss Mug"
    end

    test "the next batch is told in days, and All stores says how many there are", %{conn: conn} do
      world = World.world() |> World.store(:tea) |> mugs()

      MishkaCommerce.expect_batch!(
        %{
          name: "Firing",
          arrives_in: 2,
          lines: [%{variant_id: shelf(world, :mug).id, quantity: 8}]
        },
        tenant: World.site_id(world),
        authorize?: false
      )

      view = list(conn)
      assert view |> words("commerce-stock-tile-coming") |> unmarked() =~ "1 batch, in 2 days"
      assert view |> words("commerce-stock-all") |> unmarked() =~ "All 2 stores."
    end
  end

  describe "counting the shelf" do
    defp counting(view, typed) do
      click(view, "commerce-stock-count")

      rows = Map.new(typed, fn {id, units} -> {id, %{"to_sell" => units}} end)
      form = element(view, "[data-testid=commerce-stock-grid]")
      render_change(form, %{"rows" => rows})
      {form, rows}
    end

    test "Enter saves what stands in the box and keeps it drawn there", %{
      site: site,
      world: world
    } do
      world = mugs(world)
      id = shelf(world, :mug).id
      view = list(admin_conn(site, @keeper))
      click(view, "commerce-stock-count")

      html =
        view
        |> element("[data-testid=commerce-stock-grid]")
        |> render_submit(%{"rows" => %{id => %{"to_sell" => "9"}}})

      box = html |> LazyHTML.from_fragment() |> LazyHTML.query("[name='rows[#{id}][to_sell]']")
      assert LazyHTML.attribute(box, "value") == ["9"]
      at_rest(view)
      assert_stock(world, :mug, to_sell: 9)
    end

    test "every line tells its time on the clock of the store", %{conn: conn} do
      world = World.world() |> World.store(:tea, time_zone: "Asia/Tokyo") |> mugs()

      Repo.update_all(
        from(m in "mishka_commerce_stock_moves",
          where: m.site_id == type(^World.site_id(world), Ecto.UUID)
        ),
        set: [inserted_at: ~U[2026-03-10 20:00:00.000000Z]]
      )

      view = list(conn)
      assert has_element?(view, "time[title*='Mar 11']")
      refute has_element?(view, "time[title*='Mar 10']")
    end

    test "several numbers are saved together, each a line, and undone together", %{
      site: site,
      world: world
    } do
      world = world |> mugs() |> sells(:bowl, "Bowl") |> stocked(:bowl, 4)
      [mug, bowl] = for name <- [:mug, :bowl], do: shelf(world, name).id
      view = list(admin_conn(site, @keeper))
      {form, rows} = counting(view, %{mug => "11", bowl => "0"})
      render_submit(form, %{"rows" => rows})
      html = at_rest(view)

      assert unmarked(html) =~ "The count is saved: 2 variants changed."
      world |> assert_stock(:mug, to_sell: 11) |> assert_stock(:bowl, state: :sold_out)

      undo(view)
      world |> assert_stock(:mug, to_sell: 12) |> assert_stock(:bowl, to_sell: 4)
    end

    test "a wrong number stops the count and is named", %{site: site, world: world} do
      world = world |> mugs() |> sells(:bowl, "Bowl") |> stocked(:bowl, 4)
      [mug, bowl] = for name <- [:mug, :bowl], do: shelf(world, name).id
      view = list(admin_conn(site, @keeper))
      {form, rows} = counting(view, %{mug => "11", bowl => "-3"})
      render_submit(form, %{"rows" => rows})

      assert unmarked(at_rest(view)) =~ "Type a whole number from 0 to 99,999"
      world |> assert_stock(:mug, to_sell: 12) |> assert_stock(:bowl, to_sell: 4)
    end

    test "a number counted before a sale does not write over it", %{site: site, world: world} do
      world = mugs(world)
      %{id: id} = shelf(world, :mug)
      view = list(admin_conn(site, @keeper))
      {form, rows} = counting(view, %{id => "11"})
      {:ok, _hold} = hold(world, :ana, mug: 3)
      at_rest(view)
      render_submit(form, %{"rows" => rows})
      html = unmarked(at_rest(view))
      assert html =~ "Somebody changed this to “9” meanwhile. Save again to keep yours."
      assert_stock(world, :mug, on_shelf: 12, held: 3)

      render_submit(form, %{"rows" => rows})
      at_rest(view)
      assert_stock(world, :mug, to_sell: 11, held: 3)
    end

    test "a number typed after a sale, over the box that still shows the old one, is asked first",
         %{
           site: site,
           world: world
         } do
      world = mugs(world)
      %{id: id} = shelf(world, :mug)
      view = list(admin_conn(site, @keeper))
      click(view, "commerce-stock-count")
      {:ok, _hold} = hold(world, :ana, mug: 3)
      at_rest(view)
      assert has_element?(view, "[name='rows[#{id}][to_sell]'][value='12']")
      assert view |> words("commerce-stock-cell-to_sell-newer") |> unmarked() =~ "Now it is 9."

      form = element(view, "[data-testid=commerce-stock-grid]")
      rows = %{"rows" => %{id => %{"to_sell" => "11"}}}
      render_submit(form, rows)
      assert unmarked(at_rest(view)) =~ "Somebody changed this to “9” meanwhile"
      assert_stock(world, :mug, on_shelf: 12, held: 3)
      render_submit(form, rows)
      at_rest(view)
      assert_stock(world, :mug, to_sell: 11, held: 3)
    end

    test "a refused number typed again, or another one, is counted against what is there now", %{
      site: site,
      world: world
    } do
      world = mugs(world)
      %{id: id} = shelf(world, :mug)
      view = list(admin_conn(site, @keeper))
      {form, rows} = counting(view, %{id => "11"})
      {:ok, _hold} = hold(world, :ana, mug: 3)
      render_submit(form, %{"rows" => rows})
      assert unmarked(at_rest(view)) =~ "Somebody changed this to “9” meanwhile"

      typed = &%{"_target" => ["rows", id, "to_sell"], "rows" => %{id => %{"to_sell" => &1}}}
      for units <- ["1", "10"], do: render_change(form, typed.(units))
      refute unmarked(at_rest(view)) =~ "Somebody changed this"
      render_submit(form, %{"rows" => %{id => %{"to_sell" => "10"}}})
      at_rest(view)
      assert_stock(world, :mug, to_sell: 10, held: 3)
    end

    defp two_places(world) do
      world = world |> mugs(6) |> place(:room)
      {:ok, _moved} = move(world, 2, World.thing(world, :room).id)
      world
    end

    defp there(world, place) do
      %{by_place: places} = Ash.load!(shelf(world, :mug), :by_place, authorize?: false)
      Enum.find_value(places, &(&1.id == place && &1.free))
    end

    test "of a store with two places is of the one the person stands before", %{
      site: site,
      world: world
    } do
      world = two_places(world)
      room = World.thing(world, :room).id
      id = shelf(world, :mug).id
      view = list(admin_conn(site, @keeper))
      click(view, "commerce-stock-count")
      refute has_element?(view, "[data-testid=commerce-stock-grid]")

      view |> element("[data-testid=commerce-stock-which-place]", "Storeroom") |> render_click()
      html = unmarked(at_rest(view))
      assert html =~ "Counting the shelf: Storeroom"
      assert html =~ "In Storeroom · 4 in Shop"
      assert view |> words("commerce-stock-grid") |> unmarked() =~ ~r/On the shelf\s+2\s/
      assert has_element?(view, "[name='rows[#{id}][to_sell]'][value='2']")

      form = element(view, "[data-testid=commerce-stock-grid]")
      render_submit(form, %{"rows" => %{id => %{"to_sell" => "5"}}})
      assert unmarked(at_rest(view)) =~ "The count is saved: 1 variant changed."
      assert {there(world, room), there(world, shop(world).id)} == {5, 4}

      undo(view)
      assert {there(world, room), there(world, shop(world).id)} == {2, 4}
    end

    test "is offered by an open place, and what was typed for one is never saved for another", %{
      site: site,
      world: world
    } do
      world = two_places(world)
      room = World.thing(world, :room).id
      view = list(admin_conn(site, @keeper))
      render_hook(view, "stock_place", %{"id" => room})
      click(view, "commerce-stock-place-count")
      assert unmarked(render(view)) =~ "Counting the shelf: Storeroom"

      render_hook(view, "stock_count", %{"place" => shop(world).id})
      assert unmarked(at_rest(view)) =~ "Counting the shelf: Storeroom"
      refute has_element?(view, "[data-testid=commerce-stock-place-count]")
    end

    test "with one place asks nothing and names none", %{site: site, world: world} do
      world = mugs(world)
      view = list(admin_conn(site, @keeper))
      click(view, "commerce-stock-count")
      assert has_element?(view, "[name='rows[#{shelf(world, :mug).id}][to_sell]'][value='12']")
      refute unmarked(render(view)) =~ "In Shop"
    end

    test "on All stores counts the Shop of each, and one place the rows of its store", %{
      conn: conn
    } do
      tea = World.world() |> World.store(:tea) |> two_places()
      other = World.world() |> World.store(:other) |> sells(:bowl, "Foreign Bowl")
      other = stocked(other, :bowl, 3)
      view = list(conn)
      click(view, "commerce-stock-count")
      assert has_element?(view, "[name='rows[#{shelf(tea, :mug).id}][to_sell]'][value='4']")
      assert has_element?(view, "[name='rows[#{shelf(other, :bowl).id}][to_sell]'][value='3']")
      assert unmarked(render(view)) =~ "In Shop · 2 in Storeroom"

      view
      |> element("[data-testid=commerce-stock-grid]")
      |> render_submit(%{"rows" => %{shelf(tea, :mug).id => %{"to_sell" => "1"}}})

      at_rest(view)
      room = World.thing(tea, :room).id
      assert {there(tea, shop(tea).id), there(tea, room)} == {1, 2}
      click(view, "commerce-stock-grid-cancel")

      render_hook(view, "stock_place", %{"id" => World.thing(tea, :room).id})
      click(view, "commerce-stock-place-count")
      assert has_element?(view, "[name='rows[#{shelf(tea, :mug).id}][to_sell]'][value='2']")
      refute has_element?(view, "[name='rows[#{shelf(other, :bowl).id}][to_sell]']")
    end

    test "shows every variant, whatever the tab was, and says what to type", %{
      site: site,
      world: world
    } do
      world = Enum.reduce(1..14, world, &sells(&2, :"mug_#{&1}", "Mug #{&1}"))
      world = stocked(world, :mug_1, 2)
      view = list(admin_conn(site, @keeper))
      filter(view, %{"tab" => "low"})
      html = click(view, "commerce-stock-count")

      assert html =~ "Only the rows you change are saved."

      assert html |> LazyHTML.from_fragment() |> LazyHTML.query("[name^='rows[']") |> Enum.count() ==
               14

      counting_on(view, shelf(world, :mug_1).id, "3")
      assert words(view, "commerce-stock-grid-bar") =~ "1 variant changed"

      view |> element("[data-testid=commerce-stock-grid]") |> render_submit()
      at_rest(view)
      assert view |> words("commerce-stock-grid-cancel") |> String.trim() == "Cancel"
      click(view, "commerce-stock-grid-cancel")
      refute has_element?(view, "[data-testid=commerce-stock-grid]")
    end

    test "a link of the menu asks before what was counted is lost", %{site: site, world: world} do
      world = mugs(world)
      %{id: id} = shelf(world, :mug)
      view = list(admin_conn(site, @keeper))
      click(view, "commerce-stock-count")
      assert has_element?(view, "[phx-hook=PbLeaveGuard][data-armed=false]")
      counting_on(view, id, "11")
      assert has_element?(view, "[phx-hook=PbLeaveGuard][data-armed=true]")

      render_hook(view, "leaving", %{"to" => "/admin/dashboard/commerce"})
      assert has_element?(view, "[role=alertdialog]", "Leave the grid?")
      view |> element("[role=alertdialog] button", "Keep editing") |> render_click()
      assert has_element?(view, "[phx-hook=PbLeaveGuard][data-armed=true]")

      render_hook(view, "leaving", %{"to" => "/admin/dashboard/commerce"})
      view |> element("[role=alertdialog]") |> render_submit()
      assert_redirect(view, "/admin/dashboard/commerce")
      assert_stock(world, :mug, to_sell: 12)
    end

    defp counting_on(view, id, units) do
      view
      |> element("[data-testid=commerce-stock-grid]")
      |> render_change(%{"rows" => %{id => %{"to_sell" => units}}})
    end
  end

  describe "what each thing looks like" do
    test "a row, its drawer, a batch and the log show the colour and the icon of the variant", %{
      site: site,
      world: world
    } do
      glaze = [%{name: "Glaze", values: ["Moss"], looks: %{"Moss" => %{color: "#8f9f7c"}}}]
      world = sells(world, :mug, "Mug", options: glaze, icon: "cup") |> stocked(:mug, 3)
      %{media_id: id} = world |> Catalogue.read(:mug, :photos) |> hd()
      Media |> Ash.get!(id, tenant: site.id, authorize?: false) |> Ash.destroy!(authorize?: false)
      %{id: variant} = Catalogue.variant(world, :mug)

      MishkaCommerce.expect_batch!(
        %{name: "Kiln load", arrives_in: 3, lines: [%{variant_id: variant, quantity: 5}]},
        tenant: site.id,
        authorize?: false
      )

      view = list(admin_conn(site, @keeper))
      tile = "[style*='#8f9f7c']"
      assert has_element?(view, "#commerce-stock #{tile} svg")
      assert has_element?(view, "[data-testid=commerce-stock-coming] #{tile}")
      assert has_element?(view, "[data-testid=commerce-stock-log] #{tile}")

      render_click(view, "stock_open", %{"id" => variant})
      at_rest(view)
      assert has_element?(view, "[data-testid=commerce-stock-variant-look] #{tile}")
    end

    test "a draft and a product with no option are in the list, and say so", %{
      site: site,
      world: world
    } do
      texts = [%{language: Catalogue.main(world), name: "Bud vase"}]

      world =
        sells(world, :mug, "Mug") |> stocked(:mug, 3) |> Catalogue.draft(:vase, texts: texts)

      %{id: variant} = Catalogue.variant(world, :vase)

      MishkaCommerce.expect_batch!(
        %{name: "Kiln load", arrives_in: 3, lines: [%{variant_id: variant, quantity: 5}]},
        tenant: site.id,
        authorize?: false
      )

      view = list(admin_conn(site, @keeper))
      html = view |> element("#commerce-stock") |> render()
      assert html =~ "One size"
      assert html =~ "draft"
      assert [_top, rows] = String.split(html, "Bud vase", parts: 2)
      assert rows =~ "Mug"
      assert words(view, "commerce-stock-coming") =~ "Bud vase, One size"
    end
  end

  describe "the log" do
    test "its switch shows the changes by hand, those of orders, or all", %{
      site: site,
      world: world
    } do
      world = mugs(world)
      {:ok, _taken} = take(world, :ana, mug: 1)
      {:ok, _sent} = ship(world, :ana, :parcel, mug: 1)
      view = list(admin_conn(site, @keeper))
      rows = fn -> words(view, "commerce-stock-log") end
      assert rows.() =~ "Sent to a buyer"
      assert rows.() =~ "+12"

      click(view, "commerce-stock-log-way-hand")
      assert has_element?(view, "[data-testid=commerce-stock-log-way-hand][aria-pressed=true]")
      refute rows.() =~ "Sent to a buyer"
      assert rows.() =~ "+12"

      click(view, "commerce-stock-log-way-orders")
      assert rows.() =~ "Sent to a buyer"
      refute rows.() =~ "+12"

      stocked(world, :mug, 5)
      send(view.pid, {:commerce, "stock", "changed", %{id: nil, site_id: site.id}})
      at_rest(view)
      refute rows.() =~ "+5"
      click(view, "commerce-stock-log-way-all")
      assert rows.() =~ "+5"
    end
  end

  describe "the list" do
    test "its tab, search and order are in the address, and open from it", %{
      site: site,
      world: world
    } do
      world |> mugs() |> sells(:bowl, "Ash Bowl")
      conn = admin_conn(site, @keeper)
      view = list(conn)
      filter(view, %{"tab" => "sold_out", "q" => "ash", "order" => "name"})
      path = assert_patch(view)

      {:ok, again, _html} = live(conn, path)
      at_rest(again)
      assert has_element?(again, "#commerce-stock", "Ash Bowl")
      refute has_element?(again, "#commerce-stock", "Moss Mug")
      assert has_element?(again, "#commerce-stock [name=q][value=ash]")
    end

    test "a SKU finds its own variant, and a name every variant of the product", %{
      site: site,
      world: world
    } do
      two =
        for size <- ["Small", "Large"],
            do: %{sku: "MUG-#{size}", price: 2000, option_values: %{"Size" => size}}

      sells(world, :mug, "Moss Mug",
        options: [%{name: "Size", values: ["Small", "Large"]}],
        variants: two
      )

      view = list(admin_conn(site, @keeper))

      for text <- ["mug-large", "large"] do
        filter(view, %{"q" => text})
        assert has_element?(view, "#commerce-stock", "MUG-Large")
        refute has_element?(view, "#commerce-stock", "MUG-Small")
      end

      filter(view, %{"q" => "moss"})
      assert has_element?(view, "#commerce-stock", "MUG-Small")
    end

    test "tabs, search and views narrow it", %{site: site, world: world} do
      world
      |> mugs()
      |> sells(:bowl, "Ash Bowl")
      |> Catalogue.draft(:vase)

      view = list(admin_conn(site, @keeper))
      html = filter(view, %{"tab" => "sold_out"})
      assert html =~ "Ash Bowl"
      refute has_element?(view, "#commerce-stock", "Moss Mug")

      filter(view, %{"tab" => "", "q" => "moss"})
      assert has_element?(view, "#commerce-stock", "Moss Mug")
      refute has_element?(view, "#commerce-stock", "Ash Bowl")

      filter(view, %{"q" => ""})
      view |> element("#commerce-stock button", "Low or sold out, nothing") |> render_click()
      at_rest(view)
      assert has_element?(view, "[data-testid=commerce-stock-mark]")
      refute has_element?(view, "#commerce-stock", "Moss Mug")

      click(view, "commerce-stock-mark-clear")
      refute has_element?(view, "[data-testid=commerce-stock-mark]")
      assert has_element?(view, "#commerce-stock", "Moss Mug")
    end

    test "hostile text is text, in a name and in the search", %{site: site, world: world} do
      world |> sells(:mug, "<script>alert(1)</script>") |> stocked(:mug, 1)
      view = list(admin_conn(site, @keeper))
      refute render(view) =~ "<script>alert(1)"
      assert filter(view, %{"q" => "'; drop table x; --"}) =~ "No variant matches"
      assert filter(view, %{"q" => "", "tab" => "' or 1=1"}) =~ "alert(1)"
    end

    test "what another person changes shows without a reload", %{site: site, world: world} do
      world = mugs(world)
      view = list(admin_conn(site, @keeper))
      stocked(world, :mug, 30)
      send(view.pid, {:commerce, "stock", "changed", %{id: nil, site_id: site.id}})
      at_rest(view)
      assert words(view, "commerce-stock-tile-to-sell") =~ "42"
    end
  end

  describe "batches" do
    test "one is expected, received and taken back", %{site: site, world: world} do
      world = mugs(world, 1)
      view = list(admin_conn(site, @keeper))
      click(view, "commerce-stock-expect")

      pick(view, shelf(world, :mug).id)

      submit(view, "commerce-stock-batch", %{
        "name" => "Kiln firing 49",
        "arrives_in" => "3",
        "units_of" => %{shelf(world, :mug).id => "12"},
        "supplier" => "Our studio"
      })

      assert [%{id: id}] = MishkaCommerce.list_batches!(tenant: site.id, authorize?: false)
      assert words(view, "commerce-batches") =~ "Kiln firing 49"
      assert_stock(world, :mug, coming: 12, to_sell: 1)

      send(view.pid, {:row_action, "batch_receive", %{"id" => id}})

      assert_push_event(view, "gervaz:exec-js", %{
        target: "commerce-stock-expect",
        js: "[[\"focus\"" <> _
      })

      assert unmarked(at_rest(view)) =~ "Kiln firing 49 is on the shelf: 12 units."
      assert_stock(world, :mug, coming: 0, to_sell: 13)

      send(view.pid, {:row_action, "batch_receive", %{"id" => id}})
      at_rest(view)
      assert_stock(world, :mug, to_sell: 13)
      assert_adds_up(world)
    end
  end

  describe "a batch of several variants" do
    test "each has its own units, and they are received together", %{site: site, world: world} do
      world = mugs(world, 1) |> sells(:bowl, "Batch Bowl")
      ids = Enum.map([:mug, :bowl], &shelf(world, &1).id)
      view = list(admin_conn(site, @keeper))
      click(view, "commerce-stock-expect")
      refute has_element?(view, "[data-role=commerce-units-each]")
      Enum.each(ids, &pick(view, &1))

      for id <- ids do
        assert has_element?(
                 view,
                 "[data-role=commerce-units-each] input[name$='[#{id}]'][value='12']"
               )
      end

      [mug, bowl] = ids

      submit(view, "commerce-stock-batch", %{
        "name" => "Mixed firing",
        "arrives_in" => "3",
        "units_of" => %{mug => "5", bowl => "0"}
      })

      assert unmarked(render(view)) =~ "a whole number from 1 to 9,999"
      assert [] = MishkaCommerce.list_batches!(tenant: site.id, authorize?: false)

      submit(view, "commerce-stock-batch", %{
        "name" => "Mixed firing",
        "arrives_in" => "3",
        "units_of" => %{mug => "5", bowl => "7"}
      })

      assert [%{id: id}] = MishkaCommerce.list_batches!(tenant: site.id, authorize?: false)
      assert_stock(world, :mug, coming: 5, to_sell: 1)
      assert_stock(world, :bowl, coming: 7, to_sell: 0)

      send(view.pid, {:row_action, "batch_receive", %{"id" => id}})
      at_rest(view)
      assert_stock(world, :mug, coming: 0, to_sell: 6)
      assert_stock(world, :bowl, coming: 0, to_sell: 7)
      assert_adds_up(world)
    end

    test "what is typed and not picked is refused, and the picks stay", %{
      site: site,
      world: world
    } do
      world = mugs(world, 1)
      %{id: id} = shelf(world, :mug)
      view = list(admin_conn(site, @keeper))
      click(view, "commerce-stock-expect")
      pick(view, id)

      picker = element(view, "#commerce-stock-batch [phx-hook$=SearchSelect][id*=variant_ids]")
      render_hook(picker, "relation_focus", %{"filter" => "variant_ids"})

      render_hook(picker, "relation_search", %{
        "filter" => "variant_ids",
        "_search_variant_ids" => "no such thing"
      })

      values = %{"name" => "Firing", "arrives_in" => "3", "units_of" => %{id => "5"}}
      submit(view, "commerce-stock-batch", values)
      assert unmarked(render(view)) =~ "is not in the list. Pick one from it."
      assert [] = MishkaCommerce.list_batches!(tenant: site.id, authorize?: false)
      assert has_element?(view, "[data-role=commerce-units-each] input[name$='[#{id}]']")
    end

    test "a variant taken off again is not in it", %{site: site, world: world} do
      world = mugs(world, 1) |> sells(:bowl, "Batch Bowl")
      ids = [mug, bowl] = Enum.map([:mug, :bowl], &shelf(world, &1).id)
      view = list(admin_conn(site, @keeper))
      click(view, "commerce-stock-expect")
      Enum.each(ids ++ [bowl], &pick(view, &1))
      refute has_element?(view, "[data-role=commerce-units-each] input[name$='[#{bowl}]']")

      submit(view, "commerce-stock-batch", %{
        "name" => "Only mugs",
        "arrives_in" => "3",
        "units_of" => %{mug => "5", bowl => "7"}
      })

      assert_stock(world, :mug, coming: 5)
      assert_stock(world, :bowl, coming: 0)
    end
  end

  describe "places" do
    test "one is added, filled, and removed only while it is empty", %{site: site, world: world} do
      Application.put_env(:mishka_commerce, :live_every, :timer.hours(1))
      on_exit(fn -> Application.put_env(:mishka_commerce, :live_every, 0) end)
      world = mugs(world)
      view = list(admin_conn(site, @keeper))
      click(view, "commerce-stock-place-add")
      submit(view, "commerce-stock-place-form", %{"name" => "Storeroom", "note" => "Behind"})

      assert words(view, "commerce-stock-places") =~
               "The places of this store are Shop and Storeroom."

      undo(view)
      assert words(view, "commerce-stock-places") =~ "Shop is the one place of this store."
      click(view, "commerce-stock-place-add")
      submit(view, "commerce-stock-place-form", %{"name" => "Storeroom", "note" => "Behind"})

      places = MishkaCommerce.list_places!(tenant: site.id, authorize?: false)
      assert %{id: room} = Enum.find(places, &(&1.name == "Storeroom"))
      assert %{id: shop} = Enum.find(places, & &1.main)

      click(view, "commerce-stock-move-open")

      html =
        submit(view, "commerce-stock-move", %{
          "from_id" => shop,
          "to_id" => room,
          "variant_id" => shelf(world, :mug).id,
          "units" => "5"
        })

      assert unmarked(html) =~ "5 units of Moss Mug moved."
      assert_stock(world, :mug, to_sell: 12, on_shelf: 12)

      assert unmarked(render_hook(view, "stock_place", %{"id" => room})) =~ "5 units"
      render_hook(view, "place_remove", %{"id" => room})
      at_rest(view)
      assert length(MishkaCommerce.list_places!(tenant: site.id, authorize?: false)) == 2
    end
  end

  test "what is pressed is the place that was drawn, whichever was opened since", %{site: site} do
    scope = [tenant: site.id, authorize?: false]

    [room, stall] =
      for name <- ["Storeroom", "Stall"], do: MishkaCommerce.add_place!(%{name: name}, scope)

    view = list(admin_conn(site, @keeper))
    render_hook(view, "stock_place", %{"id" => stall.id})

    view
    |> with_target("#commerce-stock-place-form-host")
    |> render_click("open", %{record_id: room.id})

    assert view |> at_rest() |> unmarked() =~ "Change Storeroom"
    render_hook(view, "place_remove", %{"id" => room.id})
    at_rest(view)
    names = for %{name: name} <- MishkaCommerce.list_places!(scope), do: name
    assert "Stall" in names
    refute "Storeroom" in names
  end

  test "a rule is turned by whoever may change the settings", %{site: site} do
    view = list(admin_conn(site, @keeper ++ ["admin:dashboard:commerce:settings"]))
    render_hook(view, "stock_rule", %{"rule" => "hide"})
    assert Settings.get("commerce.stock.hide_sold_out", site.id)
  end

  test "a longer list costs the page no query per row", %{site: site, world: world} do
    world = mugs(world)
    conn = admin_conn(site, @keeper)
    asked(conn)
    few = asked(conn)

    for n <- 1..9, reduce: world do
      world -> world |> Catalogue.live(:"pot#{n}") |> stocked(:"pot#{n}", n)
    end

    assert few > 0
    assert asked(conn) - few < 5
  end

  defp asked(conn) do
    counter = :counters.new(1, [])
    id = make_ref()

    :telemetry.attach(id, [:mishka_commerce, :repo, :query], &__MODULE__.count/4, counter)
    view = list(conn)
    at_rest(view)
    :telemetry.detach(id)
    GenServer.stop(view.pid)
    :counters.get(counter, 1)
  end

  @doc false
  def count(_event, _measurements, _metadata, counter), do: :counters.add(counter, 1, 1)

  test "a plugin's part shows in each place, for whoever may see it", %{
    site: site,
    store: store,
    world: world
  } do
    mugs(world)
    Enum.each([StockFilter, StockPlaces], &Test.plug_in(store, &1))
    view = list(admin_conn(site, @keeper))
    assert has_element?(view, "#commerce-stock [data-testid=test-stock-filter]")

    assert has_element?(
             view,
             "[data-testid=commerce-stock-places] [data-testid=test-stock-places]"
           )

    reader = list(admin_conn(site, @catalogue))
    refute has_element?(reader, "[data-testid=test-stock-filter]")
    refute has_element?(reader, "[data-testid=test-stock-places]")
  end
end
