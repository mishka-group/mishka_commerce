# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.CollectionsElsewhereTest do
  @moduledoc "Collections on the pages that are not theirs: Products, One product, the editor and the discounts."

  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Catalogue, except: [live: 2, live: 3, words: 2]
  import MishkaCommerce.Test.World, except: [store: 1, store: 2]

  alias MishkaCommerce.Catalogue.Collections
  alias MishkaCommerce.Test.World

  @moduletag :store
  @commerce "/admin/dashboard/commerce"
  @products @commerce <> "/products"
  @table "#commerce-products-table_commerce_products"
  @editor "#commerce-product-editor-form"
  @keeper ["admin:dashboard:commerce:catalogue"]
  @seller ["admin:dashboard:commerce:discount" | @keeper]

  setup %{store: store, site: site} do
    world =
      %{World.world() | here: :shop, stores: %{shop: store}}
      |> selling(:mug, 2_000)
      |> selling(:bowl, 9_000)
      |> selling(:vase, 9_000)
      |> collection(:table, products: [:mug])
      |> collection(:cheap, rules: [{"price", "under", 3_000}])

    %{world: world, keeper: admin_conn(site, @keeper), seller: admin_conn(site, @seller)}
  end

  defp selling(world, name, price),
    do: MishkaCommerce.Test.Catalogue.live(world, name, price: price)

  defp open(conn, path) do
    {:ok, view, _html} = live(conn, path)
    at_rest(view)
    view
  end

  defp row(world, name), do: "#{@table}-#{thing(world, name).id}"
  defp named(world, name), do: thing(world, name).name

  defp held(world, name) do
    thing(world, name)
    |> Collections.query()
    |> Ash.read!()
    |> Enum.map(& &1.id)
  end

  defp ids(world, names), do: Enum.map(names, &thing(world, &1).id)

  describe "Products" do
    test "says the collections of each, and narrows to one or to none", %{
      keeper: keeper,
      world: world
    } do
      view = open(keeper, @products)
      mug = view |> element(row(world, :mug)) |> render()
      assert mug =~ named(world, :table)
      assert mug =~ named(world, :cheap)
      assert words(view, "commerce-products-stat-loose") =~ "2"

      view = open(keeper, @products <> "?products_filter_collection=none")
      refute has_element?(view, row(world, :mug))
      assert has_element?(view, row(world, :bowl))

      view =
        open(keeper, @products <> "?products_filter_collection=#{thing(world, :cheap).id}")

      assert has_element?(view, row(world, :mug))
      refute has_element?(view, row(world, :bowl))
    end

    test "puts the ticked ones in a collection, and takes them out again", %{
      keeper: keeper,
      world: world
    } do
      view = open(keeper, @products)

      for name <- [:bowl, :vase],
          do: view |> element("#{row(world, name)} input[type=checkbox]") |> render_click()

      view |> element(~s([phx-value-action="collection"])) |> render_click()
      at_rest(view)

      form = "#commerce-products-collect form"

      view
      |> form(form, %{"form" => %{"collection_id" => thing(world, :table).id}})
      |> render_submit()

      at_rest(view)
      assert Enum.sort(held(world, :table)) == Enum.sort(ids(world, [:mug, :bowl, :vase]))
      assert hd(held(world, :table)) == thing(world, :mug).id
      assert view |> element(row(world, :bowl)) |> render() =~ named(world, :table)

      view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
      at_rest(view)
      assert held(world, :table) == ids(world, [:mug])
    end
  end

  test "One product names its collections, and shows what shares one", %{
    keeper: keeper,
    world: world
  } do
    MishkaCommerce.add_to_collection!(
      thing(world, :table),
      ids(world, [:vase]),
      as(person(world, :owner))
    )

    view = open(keeper, @products <> "/#{thing(world, :mug).id}")
    chips = words(view, "commerce-product-collections")
    assert chips =~ named(world, :table)
    assert chips =~ named(world, :cheap)
    beside = view |> element("[data-testid=commerce-product-related]") |> render()
    assert beside =~ thing(world, :vase).id
    refute beside =~ thing(world, :bowl).id

    view = open(keeper, @products <> "/#{thing(world, :bowl).id}")
    assert words(view, "commerce-product-collections") =~ "In no collection"
  end

  describe "the editor" do
    test "ticks the collections by hand and saves them with the product", %{
      keeper: keeper,
      world: world
    } do
      world = collection(world, :gifts, products: [:bowl])
      view = open(keeper, @products <> "/#{thing(world, :mug).id}/edit")

      assert has_element?(
               view,
               "#{@editor} input[name='form[collection_ids][]'][value='#{thing(world, :table).id}'][checked]"
             )

      assert words(view, "commerce-editor-by-rule") =~ named(world, :cheap)

      view
      |> element(@editor)
      |> render_change(%{"form" => %{"collection_ids" => ["", thing(world, :gifts).id]}})

      at_rest(view)
      view |> form(@editor) |> render_submit()
      at_rest(view)

      assert held(world, :table) == []
      assert held(world, :gifts) == ids(world, [:bowl, :mug])
    end

    test "leaves them alone when nobody touched them", %{keeper: keeper, world: world} do
      view = open(keeper, @products <> "/#{thing(world, :mug).id}/edit")
      view |> element(@editor) |> render_change(%{"form" => %{"type" => "Drinkware"}})
      at_rest(view)
      view |> form(@editor) |> render_submit()
      at_rest(view)
      assert held(world, :table) == ids(world, [:mug])
    end

    test "keeps what somebody else did to its collections meanwhile", %{
      keeper: keeper,
      world: world
    } do
      world = world |> collection(:gifts) |> collection(:sale)
      view = editor(keeper, world, :mug)
      tick(view, world, [:table, :gifts])
      put_in_collection(world, :sale, :mug)
      save(view)
      for name <- [:table, :gifts, :sale], do: assert(held(world, name) == ids(world, [:mug]))

      view = editor(keeper, world, :bowl)
      view |> element(@editor) |> render_change(%{"form" => %{"type" => "Tableware"}})
      put_in_collection(world, :sale, :bowl)
      save(view)
      assert held(world, :sale) == ids(world, [:mug, :bowl])
    end

    test "takes in what a save meanwhile ticked, beside its own", %{keeper: keeper, world: world} do
      world = world |> collection(:gifts) |> collection(:sale)
      view = editor(keeper, world, :mug)
      tick(view, world, [:table, :gifts])

      other = editor(keeper, world, :mug)
      tick(other, world, [:table, :sale])
      save(other)

      assert save(view) =~ "Somebody else saved this"
      for name <- [:table, :gifts, :sale], do: assert(ticked?(view, world, name))
      save(view)
      for name <- [:table, :gifts, :sale], do: assert(held(world, name) == ids(world, [:mug]))
    end

    test "offers what was ticked and not saved on the next visit", %{keeper: keeper, world: world} do
      world = collection(world, :gifts)
      view = editor(keeper, world, :mug)
      tick(view, world, [:gifts])
      send(view.pid, :editor_keep)
      at_rest(view)

      again = editor(keeper, world, :mug)
      assert ticked?(again, world, :table)
      again |> element("[data-testid=commerce-editor-bring-back]") |> render_click()
      at_rest(again)
      assert ticked?(again, world, :gifts)
      refute ticked?(again, world, :table)
      save(again)
      assert held(world, :gifts) == ids(world, [:mug])
      assert held(world, :table) == []
    end

    test "takes a save back out of the collection it was put in, and of no other", %{
      keeper: keeper,
      world: world
    } do
      world = world |> collection(:gifts) |> collection(:sale)
      view = editor(keeper, world, :mug)
      tick(view, world, [:table, :gifts])
      save(view)
      assert held(world, :gifts) == ids(world, [:mug])
      put_in_collection(world, :sale, :mug)

      view |> element("[phx-click=gervaz_toast_undo]") |> render_click()
      at_rest(view)
      assert held(world, :gifts) == []
      for name <- [:table, :sale], do: assert(held(world, name) == ids(world, [:mug]))
    end

    test "offers no Undo for a place in a collection that is gone", %{
      keeper: keeper,
      world: world
    } do
      view = editor(keeper, world, :mug)
      tick(view, world, [])
      save(view)
      assert held(world, :table) == []
      refute has_element?(view, "[phx-click=gervaz_toast_undo]")
    end
  end

  defp editor(conn, world, name), do: open(conn, @products <> "/#{thing(world, name).id}/edit")

  defp tick(view, world, names) do
    view
    |> element(@editor)
    |> render_change(%{"form" => %{"collection_ids" => ["" | ids(world, names)]}})

    at_rest(view)
  end

  defp ticked?(view, world, name) do
    id = thing(world, name).id
    has_element?(view, "#{@editor} input[name='form[collection_ids][]'][value='#{id}'][checked]")
  end

  defp save(view) do
    view |> form(@editor) |> render_submit()
    at_rest(view)
  end

  defp put_in_collection(world, name, product) do
    MishkaCommerce.add_to_collection!(thing(world, name), ids(world, [product]),
      tenant: thing(world, name).site_id,
      authorize?: false
    )
  end

  test "a discount is made for a collection, and its page names it", %{
    seller: seller,
    world: world
  } do
    table = thing(world, :table)
    view = open(seller, @commerce <> "/discounts")
    view |> element("[data-testid=commerce-discounts-new]") |> render_click()
    at_rest(view)
    form = "#commerce-discount-new form"

    view
    |> element(form)
    |> render_change(%{
      "form" => %{"name" => "Table week", "code" => "TABLE", "collection_ids" => ["", table.id]}
    })

    at_rest(view)
    view |> form(form) |> render_submit()
    at_rest(view)

    assert [%{collection_ids: [id]} = discount] =
             MishkaCommerce.list_discounts!(tenant: site_id(world), authorize?: false)

    assert id == table.id
    page = open(seller, @commerce <> "/discounts/#{discount.id}")
    assert render(page) =~ table.name
  end
end
