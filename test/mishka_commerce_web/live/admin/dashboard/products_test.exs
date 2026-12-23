# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.ProductsTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Catalogue, except: [live: 2, live: 3, words: 2]
  import MishkaCommerce.Test.Stock, only: [stocked: 3]
  import MishkaCommerce.Test.World, except: [store: 1, store: 2]

  alias MishkaCmsCore.Sidebar.Counts
  alias MishkaCommerce.Catalogue.Notifiers.CountProducts
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.{Hooks, World}
  alias MishkaCommerceWeb.Design
  alias MishkaGervaz.UIAdapters.Tailwind

  @moduletag :store
  @path "/admin/dashboard/commerce/products"
  @keeper ["admin:dashboard:commerce:catalogue"]
  @stock ["admin:dashboard:commerce:stock" | @keeper]
  @table "#commerce-products-table_commerce_products"

  setup %{store: store} do
    %{world: World.world() |> shop(store)}
  end

  defp shop(world, store), do: %{world | here: :shop, stores: %{shop: store}}

  defp selling(world, name, opts \\ []),
    do: MishkaCommerce.Test.Catalogue.live(world, name, opts)

  defp opened(site, path \\ @path, names \\ @keeper) do
    {:ok, view, _html} = live(admin_conn(site, names), path)
    ready(view)
  end

  defp ready(view) do
    at_rest(view)
    view
  end

  defp choices(view, filter) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("select[name=#{filter}] option")
    |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))
  end

  defp now(world, name),
    do: Ash.get!(Product, thing(world, name).id, tenant: site_id(world), authorize?: false)

  defp name(world, name), do: world |> read(name, :texts) |> hd() |> Map.fetch!(:name)

  defp row(world, name), do: "#{@table}-#{thing(world, name).id}"

  defp picked(view, world, names) do
    for name <- names,
        do: view |> element("#{row(world, name)} input[type=checkbox]") |> render_click()

    view
  end

  defp press(view, action) do
    view |> element(~s([phx-value-action="#{action}"])) |> render_click()
    at_rest(view)
    view
  end

  defp menu(view, world, name, event) do
    view
    |> element(~s(#{row(world, name)} [phx-value-event="product_#{event}"]))
    |> render_click()

    at_rest(view)
    view
  end

  defp rows(view) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("[data-testid=commerce-products] [phx-update=stream] > *")
    |> LazyHTML.attribute("id")
  end

  defp undo(view) do
    view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
    at_rest(view)
    view
  end

  describe "the list" do
    test "the tabs, the tiles and the ready views show one count", %{site: site, world: world} do
      world |> selling(:mug) |> selling(:bowl) |> draft(:vase) |> stocked(:mug, 40)
      view = opened(site)

      assert words(view, "commerce-products-stat-live") =~ ~r/2 ?1 draft not on the site/
      assert words(view, "commerce-products-stat-low") =~ ~r/1 ?1 variant sold out/
      assert words(view, "commerce-products-filters") =~ ~r/All ?3 Live ?2 Draft ?1 Hidden ?0/
      assert words(view, "commerce-products-filters") =~ ~r/Sold out ?1 Archived ?0/
      assert has_element?(view, "[data-testid=commerce-products-view]", "Drafts, newest first")
      refute has_element?(view, "[data-testid=commerce-products-view]", "Buyers wait for it")
    end

    test "a filter in the address narrows it, and a search finds a SKU", %{
      site: site,
      world: world
    } do
      world = world |> selling(:mug, type: "Drinkware") |> draft(:vase, type: "Home")

      view = opened(site, @path <> "?products_filter_state=draft")
      assert has_element?(view, row(world, :vase))
      refute has_element?(view, row(world, :mug))

      %{sku: sku} = variant(world, :mug)
      view = opened(site, @path <> "?products_filter_q=#{sku}")
      assert has_element?(view, row(world, :mug))
      refute has_element?(view, row(world, :vase))

      view = opened(site, @path <> "?products_filter_type=Home&products_filter_order=price")
      assert has_element?(view, row(world, :vase))
      refute has_element?(view, row(world, :mug))
    end

    test "the gallery shows the same products as cards", %{site: site, world: world} do
      world = selling(world, :mug)
      view = opened(site)

      view |> element("[phx-value-template=commerce_gallery]") |> render_click()
      ready(view)
      assert render(view) =~ name(world, :mug)
      refute has_element?(view, "[role=columnheader]")
      assert_patch(view)
    end

    test "the types are those of the store, in the list and in the grid", %{
      site: site,
      world: world
    } do
      world |> selling(:mug, type: "Drinkware") |> draft(:vase, type: "Home")
      World.world() |> World.store(:other) |> draft(:bowl, type: "Foreign")

      for path <- [@path, @path <> "?grid=on"] do
        said = site |> opened(path) |> choices("type")
        assert said == ["Every type", "Drinkware", "Home"]
      end
    end

    test "a mark in the address is kept, said, and taken off", %{site: site, world: world} do
      world =
        world
        |> selling(:mug)
        |> selling(:bowl)
        |> selling(:box, parts: [mug: 1])
        |> stocked(:mug, 5)

      for path <- [@path, @path <> "?grid=on"] do
        glue = if path =~ "?", do: "&", else: "?"
        view = opened(site, path <> glue <> "products_filter_mark=sets")
        assert words(view, "commerce-products-mark") =~ "a set of other products"
        assert render(view) =~ name(world, :box)
        refute render(view) =~ variant(world, :bowl).sku

        view |> element("[data-testid=commerce-products-mark-clear]") |> render_click()
        ready(view)
        assert render(view) =~ name(world, :bowl)
        refute has_element?(view, "[data-testid=commerce-products-mark]")
      end

      view = opened(site, @path <> "?products_filter_mark=waiting")
      assert words(view, "commerce-products-mark") =~ "buyers left their email for"
      refute has_element?(view, row(world, :mug))
    end

    test "the low tile is red once something is sold out", %{site: site, world: world} do
      world = world |> selling(:mug) |> stocked(:mug, 2)
      calm = site |> opened() |> element("[data-testid=commerce-products-stat-low]") |> render()
      refute calm =~ Design.tone(:bad).fg

      selling(world, :bowl)
      loud = site |> opened() |> element("[data-testid=commerce-products-stat-low]") |> render()
      assert loud =~ Design.tone(:bad).fg
    end

    test "the sets are a ready view once there is one", %{site: site, world: world} do
      world = selling(world, :mug)
      refute site |> opened() |> has_element?("[data-testid=commerce-products-view]", "Sets")
      selling(world, :box, parts: [mug: 1])
      assert site |> opened() |> has_element?("[data-testid=commerce-products-view]", "Sets")
    end

    test "a row's menu has the keys of the stock menu, where gervaz has them", %{
      site: site,
      world: world
    } do
      world = selling(world, :mug)
      menu = site |> opened() |> element("#{row(world, :mug)} [popover]") |> render()

      if Code.ensure_loaded?(Tailwind) and function_exported?(Tailwind, :menu_hook, 0),
        do:
          assert(menu =~ ~s(phx-hook="#{Function.capture(Tailwind, :menu_hook, 0).()}"),
            else: refute(menu =~ "phx-hook")
          )
    end

    test "each move of the menu says what it does, in a line", %{site: site, world: world} do
      world = selling(world, :mug)
      menu = site |> opened() |> element("#{row(world, :mug)} [popover]") |> render()
      assert menu =~ "Back to work on it"
      assert menu =~ "Ready, but not shown"
      assert menu =~ "Put away"
    end

    test "a store with no product is told what to do", %{site: site} do
      view = opened(site)
      assert words(view, "commerce-products") =~ "No product yet"
      assert words(view, "commerce-products") =~ "Add your first product"
    end

    test "a line costs the same queries whatever their number", %{site: site, world: world} do
      count = fn ->
        elem(Test.queries(fn -> opened(site) end), 1)
      end

      world = Enum.reduce([:a, :b], world, &selling(&2, &1))
      few = count.()
      Enum.reduce([:c, :d, :e, :f, :g, :h, :i], world, &selling(&2, &1))
      assert count.() == few
    end
  end

  describe "many at once" do
    test "hides the picked ones and takes it back", %{site: site, world: world} do
      world = world |> selling(:mug) |> selling(:bowl) |> selling(:vase)
      view = site |> opened() |> picked(world, [:mug, :bowl]) |> press(:hide)

      assert unmarked(render(view)) =~ "2 products are hidden"
      assert %{status: :hidden} = now(world, :mug)
      assert %{status: :live} = now(world, :vase)

      undo(view)
      assert %{status: :live} = now(world, :mug)
      assert %{status: :live} = now(world, :bowl)
    end

    test "sets live what can be, and names the others with why", %{site: site, world: world} do
      world = world |> draft(:mug) |> draft(:bare, photos: [])
      view = site |> opened() |> picked(world, [:mug, :bare]) |> press(:publish)

      assert %{status: :live} = now(world, :mug)
      assert %{status: :draft} = now(world, :bare)
      assert unmarked(render(view)) =~ "Not live yet: #{name(world, :bare)} (no photo)"
    end

    test "asks before it archives", %{site: site, world: world} do
      world = selling(world, :mug)
      view = site |> opened() |> picked(world, [:mug]) |> press(:archive)
      assert %{status: :live} = now(world, :mug)
      assert view |> render() |> unmarked() =~ "Archive 1 product?"

      view |> element("[data-role=gervaz-question] form") |> render_submit()
      at_rest(view)
      assert %{status: :archived} = now(world, :mug)
      refute has_element?(view, row(world, :mug))
    end

    test "an Undo puts the rows back in their place, with nothing ticked", %{
      site: site,
      world: world
    } do
      names = [:mug, :bowl, :vase]
      world = Enum.reduce(names, world, &selling(&2, &1))
      view = opened(site)
      before = rows(view)
      assert [_first, _second, _third] = before

      view |> picked(world, [:bowl]) |> press(:archive)
      view |> element("[data-role=gervaz-question] form") |> render_submit()
      at_rest(view)
      assert [_first, _second] = rows(view)
      refute has_element?(view, "[data-testid=commerce-products-picked]")

      view |> undo() |> ready()
      assert rows(view) == before
      refute has_element?(view, "#{row(world, :bowl)} input[type=checkbox][checked]")
      refute has_element?(view, "[data-testid=commerce-products-picked]")
    end

    test "a move leaves nothing ticked, what was refused either", %{site: site, world: world} do
      world = draft(world, :bare, photos: [])
      view = site |> opened() |> picked(world, [:bare])
      assert has_element?(view, "#{row(world, :bare)} input[type=checkbox][checked]")
      view |> press(:publish) |> ready()
      refute has_element?(view, "#{row(world, :bare)} input[type=checkbox][checked]")
    end

    test "more than a hundred are refused in words", %{site: site} do
      view = opened(site)
      send(view.pid, {:products_picked, :hide, :too_many})
      assert unmarked(render(view)) =~ "Pick up to 100 at once"
    end

    test "an Undo leaves a product somebody changed since", %{site: site, world: world} do
      world = selling(world, :mug)
      view = site |> opened() |> picked(world, [:mug]) |> press(:hide)

      MishkaCommerce.publish_product!(now(world, :mug), %{},
        tenant: site.id,
        authorize?: false
      )

      undo(view)
      assert unmarked(render(view)) =~ "1 product was changed since"
      assert %{status: :live} = now(world, :mug)
    end
  end

  test "the number beside Products is the live ones, and follows their status", %{
    site: site,
    world: world
  } do
    world = world |> selling(:mug) |> selling(:bowl) |> draft(:vase)
    assert %{"commerce.products" => {2, :plain}} = numbers(site)

    MishkaCommerce.hide_product!(now(world, :mug), %{}, tenant: site.id, authorize?: false)
    assert %{"commerce.products" => {1, :plain}} = numbers(site)

    Counts.put("commerce.products", 0, :plain, site.id)
    assert CountProducts.count_all()[site.id] == 1
    assert %{"commerce.products" => {1, :plain}} = numbers(site)
  end

  describe "the menu of a row" do
    test "duplicates, takes back to a draft and archives after asking", %{
      site: site,
      world: world
    } do
      world = selling(world, :mug)
      view = site |> opened() |> menu(world, :mug, "duplicate")
      assert unmarked(render(view)) =~ "A draft copy is made"
      assert has_element?(view, "[data-role=gervaz-toast] a", "Open the copy")

      menu(view, world, :mug, "unpublish")
      assert %{status: :draft} = now(world, :mug)

      menu(view, world, :mug, "archive")
      assert unmarked(render(view)) =~ "Archive #{name(world, :mug)}?"
      view |> element("[data-role=gervaz-question] form") |> render_submit()
      at_rest(view)
      assert %{status: :archived} = now(world, :mug)
    end

    test "the editor opens from a row and from the head", %{site: site, world: world} do
      world = selling(world, :mug)
      view = opened(site)
      assert has_element?(view, ~s(#{row(world, :mug)} [phx-value-event="product_edit"]))
      assert has_element?(view, "[data-testid=commerce-products-new]")
    end
  end

  describe "the price grid" do
    @grid "[data-testid=commerce-variants-grid]"

    test "the column that says which variant it is stays while the prices scroll", %{
      site: site,
      world: world
    } do
      %{sku: sku} = world |> selling(:mug) |> variant(:mug)
      view = opened(site, @path <> "?grid=on")

      assert view
             |> element("[data-testid=commerce-variants] [role=cell][class*='sticky']")
             |> render() =~ sku

      assert has_element?(view, "[role=columnheader][class*='sticky']", "Variant")
      refute has_element?(view, "[role=columnheader][class*='sticky']", "Product")
    end

    defp grid(site, names), do: opened(site, @path <> "?grid=on", names)

    defp typed(view, world, name, cells) do
      %{id: id} = variant(world, name)

      view
      |> element("[data-testid=commerce-variants-grid]")
      |> render_change(%{"rows" => %{id => cells}})

      view
      |> element("[data-testid=commerce-variants-grid]")
      |> render_submit(%{"rows" => %{id => cells}})

      at_rest(view)
    end

    test "opens from the list, keeps the filters and closes again", %{site: site, world: world} do
      selling(world, :mug)
      view = opened(site, @path <> "?products_filter_state=live")
      view |> element("[data-testid=commerce-products-edit-grid]") |> render_click()
      ready(view)
      assert has_element?(view, "[data-testid=commerce-variants-grid]")

      view |> element("[data-testid=commerce-variants-grid-cancel]") |> render_click()
      ready(view)
      assert has_element?(view, "[data-testid=commerce-products-stats]")
    end

    test "saves a price, a price before and a status", %{site: site, world: world} do
      world = selling(world, :mug, price: 2800)
      view = grid(site, @keeper)
      refute has_element?(view, "[data-testid=commerce-variants-cell-shelf]")

      typed(view, world, :mug, %{"price" => "31.50", "before" => "40", "status" => "hidden"})
      assert unmarked(render(view)) =~ "Saved: 1 variant"
      assert %{price_minor: 3150, compare_at_minor: 4000} = variant(world, :mug)
      assert %{status: :hidden} = now(world, :mug)
    end

    test "saves with Enter what stands in the box, though the browser told of nothing yet", %{
      site: site,
      world: world
    } do
      world = selling(world, :mug, price: 2800)
      %{id: id} = variant(world, :mug)
      view = grid(site, @keeper)
      save = "[data-testid=commerce-variants-grid-save]"
      refute has_element?(view, save <> "[disabled]")
      assert has_element?(view, save <> "[aria-disabled=true]")

      enter = fn typed ->
        html =
          view
          |> element(@grid)
          |> render_submit(%{"rows" => %{id => %{"price" => typed}}})

        at_rest(view)
        box = html |> LazyHTML.from_fragment() |> LazyHTML.query("[name='rows[#{id}][price]']")
        [drawn] = LazyHTML.attribute(box, "value")
        {drawn, variant(world, :mug).price_minor}
      end

      # The answer to the save itself draws what was typed: the browser takes that one into a box
      # somebody stands in.
      assert enter.("31.5") == {"31.5", 3150}
      assert enter.("28.00") == {"28.00", 2800}
      assert enter.("28.00") == {"28.00", 2800}
      assert enter.("29") == {"29", 2900}
    end

    @bar "commerce-variants-grid-count"

    defp types(view, world, name, cells) do
      view
      |> element(@grid)
      |> render_change(%{"rows" => %{variant(world, name).id => cells}})
    end

    defp saves(view) do
      view |> element(@grid) |> render_submit(%{})
      ready(view)
    end

    defp narrow(view, values) do
      view |> element("form[phx-change=filter]") |> render_change(values)
      ready(view)
    end

    defp reprices(world, name, minor) do
      MishkaCommerce.reprice_variant!(variant(world, name), %{price_minor: minor},
        tenant: site_id(world),
        authorize?: false
      )
    end

    test "a wrong price says why before Save, stops it, and is named", %{site: site, world: world} do
      world = selling(world, :mug, price: 2800)
      view = grid(site, @keeper)

      for {typed, why} <- [
            {"abc", "needs a number"},
            {"0", "needs a price above 0"},
            {"-4", "needs a price above 0"},
            {"4.005", "more than 2 decimals"}
          ] do
        types(view, world, :mug, %{"price" => typed})
        assert words(view, "commerce-variants-cell-price-error") =~ why
      end

      assert words(view, @bar) =~ "1 to fix"
      refute has_element?(view, "[data-testid=commerce-variants-grid-look]")

      types(view, world, :mug, %{"price" => "abc", "status" => "hidden"})
      saves(view)
      said = view |> words("commerce-variants-grid-look") |> unmarked()
      assert said =~ "1 cell needs a look."
      assert said =~ "Price: needs a number"
      assert said =~ "Nothing is saved yet."
      assert %{price_minor: 2800} = variant(world, :mug)
      assert %{status: :live} = now(world, :mug)

      types(view, world, :mug, %{"price" => "29"})
      saves(view)
      assert %{price_minor: 2900} = variant(world, :mug)
      assert %{status: :hidden} = now(world, :mug)
    end

    test "a change stays and is saved when a filter takes its row out of sight", %{
      site: site,
      world: world
    } do
      world = world |> selling(:mug, price: 2800) |> selling(:bowl, price: 1000)
      view = grid(site, @keeper)
      types(view, world, :mug, %{"price" => "31"})

      narrow(view, %{"q" => name(world, :bowl)})
      types(view, world, :bowl, %{"price" => "12"})
      assert view |> words(@bar) |> unmarked() =~ "2 cells changed · 1 out of sight"

      narrow(view, %{"q" => "nothing is called this"})
      assert view |> words(@bar) |> unmarked() =~ "2 out of sight"
      saves(view)
      assert %{price_minor: 3100} = variant(world, :mug)
      assert %{price_minor: 1200} = variant(world, :bowl)
      assert words(view, @bar) =~ "Nothing changed yet"
    end

    test "a price somebody saved meanwhile is told, and written over only by a second save", %{
      site: site,
      world: world
    } do
      world = world |> selling(:mug, price: 2000) |> selling(:bowl, price: 1000)
      view = grid(site, @keeper)
      types(view, world, :mug, %{"price" => "14"})
      types(view, world, :bowl, %{"price" => "11"})
      reprices(world, :mug, 1300)

      saves(view)
      error = view |> words("commerce-variants-cell-price-error") |> unmarked()
      assert error =~ "Somebody changed this to “13.00” meanwhile. Save again to keep yours."
      assert %{price_minor: 1300} = variant(world, :mug)
      assert %{price_minor: 1000} = variant(world, :bowl)

      saves(view)
      assert %{price_minor: 1400} = variant(world, :mug)
      assert %{price_minor: 1100} = variant(world, :bowl)
    end

    test "a box keeps what it showed when somebody saves another price, and a save is held against that",
         %{
           site: site,
           world: world
         } do
      world = world |> selling(:mug, price: 2000) |> selling(:bowl, price: 1000)
      %{id: id} = variant(world, :mug)
      view = grid(site, @keeper)
      heard = fn -> view |> tap(&send(&1.pid, changed(site))) |> ready() end
      submit = &(view |> element(@grid) |> render_submit(%{"rows" => %{id => %{"price" => &1}}}))
      box = "[data-testid=commerce-variants-cell-price] input"

      reprices(world, :mug, 1300)
      heard.()
      assert has_element?(view, box <> "[value='20.00']")

      assert view |> words("commerce-variants-cell-price-newer") |> unmarked() =~
               "Now it is 13.00."

      # A save of the others sends the old price too: nobody typed it.
      submit.("20.00")
      ready(view)
      assert %{price_minor: 1300} = variant(world, :mug)

      submit.("14")
      ready(view)
      error = view |> words("commerce-variants-cell-price-error") |> unmarked()
      assert error =~ "Somebody changed this to “13.00” meanwhile."
      assert %{price_minor: 1300} = variant(world, :mug)
      submit.("14")
      ready(view)
      assert %{price_minor: 1400} = variant(world, :mug)
      refute has_element?(view, "[data-testid=commerce-variants-cell-price-newer]")

      reprices(world, :mug, 1500)
      reprices(world, :bowl, 1600)
      heard.()
      assert words(view, "commerce-variants-grid-show") =~ "Show the 2 that changed meanwhile"
      old = view |> render() |> box_id(id)
      view |> element("button[phx-value-id='#{id}'][phx-value-name=price]") |> render_click()
      html = render(view)
      assert has_element?(view, box <> "[value='15.00']")
      refute box_id(html, id) == old

      view |> element("[data-testid=commerce-variants-grid-show]") |> render_click()
      assert has_element?(view, box <> "[value='16.00']")
      refute has_element?(view, "[data-testid=commerce-variants-grid-show]")
      submit.("17")
      ready(view)
      assert %{price_minor: 1700} = variant(world, :mug)
    end

    defp changed(site), do: {:commerce, "products", "changed", %{id: nil, site_id: site.id}}

    defp box_id(html, id) do
      html
      |> LazyHTML.from_document()
      |> LazyHTML.query("[name='rows[#{id}][price]']")
      |> LazyHTML.attribute("id")
    end

    test "leaving with changes is asked first", %{site: site, world: world} do
      world = selling(world, :mug, price: 2000)
      view = grid(site, @keeper)
      refute has_element?(view, "[phx-hook=PbLeaveGuard][data-armed=true]")
      types(view, world, :mug, %{"price" => "14"})
      assert has_element?(view, "[phx-hook=PbLeaveGuard][data-armed=true]")

      view |> element("[data-testid=commerce-variants-grid-cancel]") |> render_click()
      assert has_element?(view, "[role=alertdialog]", "Leave the grid?")
      view |> element("[role=alertdialog] button", "Keep editing") |> render_click()
      refute has_element?(view, "[role=alertdialog]")
      assert words(view, @bar) =~ "1 cell changed"

      render_hook(view, "leaving", %{"to" => "//another.site"})
      refute has_element?(view, "[role=alertdialog]")
      render_hook(view, "leaving", %{"to" => "/admin/dashboard/commerce/stock"})
      assert has_element?(view, "[role=alertdialog]", "Leave the grid?")
      view |> element("[role=alertdialog] button", "Keep editing") |> render_click()

      view |> element("[data-testid=commerce-variants-grid-cancel]") |> render_click()
      view |> element("[role=alertdialog]") |> render_submit()
      ready(view)
      assert has_element?(view, "[data-testid=commerce-products-stats]")
      assert %{price_minor: 2000} = variant(world, :mug)
    end

    test "the shelf is not counted under what buyers hold", %{site: site, world: world} do
      world = world |> selling(:mug) |> stocked(:mug, 5)
      {:ok, _hold} = MishkaCommerce.Test.Stock.hold(world, :ana, mug: 3)
      view = grid(site, @stock)
      types(view, world, :mug, %{"shelf" => "2"})
      error = view |> words("commerce-variants-cell-shelf-error") |> unmarked()
      assert error =~ "cannot go under 3, held for buyers"
      types(view, world, :mug, %{"shelf" => "2.5"})

      assert view |> words("commerce-variants-cell-shelf-error") |> unmarked() =~
               "a whole number from 0 to 99,999"
    end

    test "who keeps the stock counts the shelf in it", %{site: site, world: world} do
      world = world |> selling(:mug) |> stocked(:mug, 5)
      view = grid(site, @stock)
      typed(view, world, :mug, %{"shelf" => "8"})
      assert %{on_shelf: 8} = MishkaCommerce.Test.Stock.shelf(world, :mug)
    end
  end

  describe "the file" do
    test "has the variants of the shown products, for who may read them", %{
      site: site,
      world: world
    } do
      world = world |> selling(:mug, price: 2800) |> draft(:vase)
      sku = variant(world, :mug).sku

      file =
        site
        |> admin_conn(@keeper)
        |> get(@path <> "/export?state=live&columns=product,sku,price")
        |> response(200)

      assert file =~ sku
      assert file =~ "28.00"
      refute file =~ variant(world, :vase).sku

      file = fn asked ->
        site |> admin_conn(@keeper) |> get(@path <> "/export" <> asked) |> response(200)
      end

      assert file.("") =~ ~r/id,name,status.*#{sku}/s
      only = file.("?ids=" <> thing(world, :vase).id)
      assert only =~ variant(world, :vase).sku
      refute only =~ sku
      refute file.("?ids=nothing") =~ sku

      assert_error_sent(404, fn ->
        get(admin_conn(site, ["admin:dashboard:commerce:order"]), @path <> "/export")
      end)
    end

    test "has the day of its store in its name", %{site: site, world: world} do
      zone = World.another_day()
      profile = World.profile(world)
      facts = %{legal_name: "Tea", address: "1 Quay", time_zone: zone}
      MishkaCommerce.set_up_store!(profile, facts, authorize?: false)

      [name] =
        site
        |> admin_conn(@keeper)
        |> get(@path <> "/export")
        |> Plug.Conn.get_resp_header("content-disposition")

      day = zone |> DateTime.now!() |> DateTime.to_date() |> Date.to_iso8601()
      assert name =~ "products-#{day}.csv"
    end

    test "is asked for in a window that knows how many it has", %{site: site, world: world} do
      selling(world, :mug)
      view = opened(site)
      view |> element("[data-testid=commerce-products-export]") |> render_click()
      at_rest(view)

      view |> element("#commerce-products-io-form form") |> render_submit(%{})
      at_rest(view)
      assert has_element?(view, "[data-testid=commerce-products-download]")
    end
  end

  describe "who sees what" do
    test "a person of another area never opens it", %{site: site} do
      assert {:error, {:redirect, _elsewhere}} =
               live(admin_conn(site, ["admin:dashboard:commerce:order"]), @path)
    end

    test "a master on All stores sees the store of each, and changes it where it lives", %{
      conn: conn,
      world: world
    } do
      other = World.world() |> store_of() |> selling(:whisk)
      world = selling(world, :mug)

      {:ok, view, _html} = live(conn, @path)
      ready(view)
      assert has_element?(view, "[data-testid=commerce-products-all-stores]")
      assert has_element?(view, "[role=columnheader]", "Store")
      assert has_element?(view, row(world, :mug))
      assert has_element?(view, row(other, :whisk))

      menu(view, other, :whisk, "hide")

      assert %{status: :hidden} = now(other, :whisk)
      assert %{status: :live} = now(world, :mug)
    end

    test "an id of another store finds nothing", %{site: site} do
      other = World.world() |> store_of() |> selling(:whisk)
      view = opened(site)
      refute has_element?(view, row(other, :whisk))

      send(view.pid, {:row_action, "product_hide", %{"id" => thing(other, :whisk).id}})
      assert render(view) =~ "That product is not here any more."
      assert %{status: :live} = now(other, :whisk)
    end

    test "a plugin's column and filter join, in the list and in the grid", %{
      site: site,
      store: store,
      world: world
    } do
      world = selling(world, :mug)

      for hook <- [Hooks.ProductColumn, Hooks.ProductFilter, Hooks.GridColumn],
          do: Test.plug_in(store, hook)

      view = opened(site)
      assert words(view, "test-stars") =~ thing(world, :mug).id
      assert has_element?(view, "[data-testid=test-rated]")

      view = opened(site, @path <> "?grid=on")
      assert words(view, "test-label") =~ variant(world, :mug).sku
      assert has_element?(view, "[data-testid=test-rated]")
    end
  end

  defp numbers(site) do
    :sys.get_state(Counts)
    Counts.for_viewer(site.id)
  end

  defp store_of(world), do: World.store(world, :other)
end
