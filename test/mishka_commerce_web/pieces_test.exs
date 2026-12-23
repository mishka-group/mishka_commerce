# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.PiecesTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Stock.Log

  alias MishkaCommerceWeb.Templates.{
    EditGrid,
    Gallery,
    GroupedList,
    Lanes,
    MiniRows,
    Rows,
    StepCards,
    Stream,
    Tracking
  }

  alias MishkaCommerceWeb.UIAdapter
  alias MishkaCommerceWeb.UIAdapter.Pieces

  @path "/admin/dashboard/commerce-pieces/tables"

  @templates [Rows, MiniRows, Gallery, Lanes, GroupedList, Stream, EditGrid, StepCards, Tracking]
  @lists [
    {"pieces-products", "Drip cone"},
    {"pieces-lanes", "#KC-1042"},
    {"pieces-mini", "Ana Ribeiro"},
    {"pieces-mails", "Thank you for your order"},
    {"pieces-events", "Order #KC-1042 was placed by Ana Ribeiro"},
    {"pieces-history", "A card was refused by the bank"},
    {"pieces-cards", "Winter mugs"},
    {"pieces-steps", "Packed"},
    {"pieces-lines", "Packed"},
    {"pieces-parcel", "Out for delivery"}
  ]

  defp classes(view, selector) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query(selector)
    |> LazyHTML.attribute("class")
  end

  describe "a text box with a limit" do
    test "says how much it takes once it is full, and is silent before" do
      for kind <- [&UIAdapter.text_input/1, &UIAdapter.textarea/1] do
        draw =
          &unmarked(render_component(kind, id: "name", name: "name", value: &1, maxlength: 5))

        assert draw.("Boxed") =~ "up to 5 characters"
        refute draw.("Box") =~ "up to"
        refute render_component(kind, id: "name", name: "name", value: "Boxed") =~ "up to"
      end
    end
  end

  test "a notice stands aside while a form window is open, so its Save and Cancel stay in reach" do
    styles = render_component(&Components.design_styles/1, [])

    assert styles =~
             "body[data-gervaz-panel=window] #gervaz-toasts{inset-inline:24px auto;align-items:flex-start}"
  end

  describe "on a phone" do
    test "the ways back over a page's title are large enough to touch" do
      crumbs = [%{label: "Products", navigate: "/products"}, %{label: "Back", press: "back"}]
      head = render_component(&Components.page_head/1, crumbs: crumbs, title: "Mug")

      targets =
        head |> LazyHTML.from_fragment() |> LazyHTML.query("nav a, nav button")

      assert Enum.count(targets) == 2

      for class <- LazyHTML.attribute(targets, "class"),
          do:
            assert(
              class =~ "max-[640px]:-my-[15px] max-[640px]:inline-block max-[640px]:py-[15px]"
            )
    end

    test "a switch with its words is high enough to touch" do
      row = render_component(&Pieces.toggle_row/1, label: "Listed", name: "listed")

      [class] =
        row |> LazyHTML.from_fragment() |> LazyHTML.query("label") |> LazyHTML.attribute("class")

      assert class =~ "max-[640px]:min-h-11"
    end

    test "the variant and the note of a stock move are read whole" do
      move = %{
        kind: :added,
        note: "Counted again",
        by: nil,
        actor_id: nil,
        shelf: nil
      }

      cell =
        render_component(&Log.what(&1.move, &1.state),
          move: move,
          state: %{current_user: %{site_id: "a"}}
        )

      lines = cell |> LazyHTML.from_fragment() |> LazyHTML.query(".truncate")
      assert Enum.count(lines) == 2

      for class <- LazyHTML.attribute(lines, "class"),
          do: assert(class =~ "max-[980px]:whitespace-normal")
    end

    test "the second line of a row is read whole", %{conn: conn} do
      row = "[data-testid=pieces-products-row] span[class*='truncate'][class*='text-[11px]']"
      classes = conn |> open() |> classes(row)
      assert classes != []
      for class <- classes, do: assert(class =~ "max-[980px]:whitespace-normal")
    end
  end

  defp open(conn, look \\ nil) do
    {:ok, view, _html} = live(conn, @path <> ((look && "?look=" <> look) || ""))
    at_rest(view)
    view
  end

  defp click(view, testid, text \\ nil),
    do: view |> element("[data-testid=#{testid}]", text) |> render_click()

  defp count(view, testid) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("[data-testid=#{testid}]")
    |> Enum.count()
  end

  @tag :store
  test "every template draws its rows", %{conn: conn} do
    view = open(conn)

    for {list, words} <- @lists,
        do: assert(words(view, list) =~ words, "#{list}: #{words(view, list)}")
  end

  @tag :store
  @tag :capture_log
  test "every template says it is empty, and says a read failed with a way to try again", %{
    conn: conn
  } do
    empty = open(conn, "empty")
    failed = open(conn, "error")

    for {list, _words} <- @lists do
      assert has_element?(empty, "[data-testid=#{list}-empty]"), list
      refute has_element?(empty, "[data-testid=#{list}-nothing-found]"), list
      assert has_element?(failed, "[data-testid=#{list}-error]"), list
      assert has_element?(failed, "[data-testid=#{list}-retry]"), list
    end

    assert words(empty, "pieces-products-empty") =~ "Add your first product"
  end

  test "every template draws grey rows before its first answer" do
    for template <- @templates do
      html =
        render_component(&template.render_loading/1,
          static: %{id: "a-list", template_options: []}
        )

      assert html =~ ~s(aria-busy="true"), inspect(template)
      assert html =~ ~s(data-testid="a-list-loading"), inspect(template)
    end
  end

  @tag :store
  test "on a phone the name keeps its room, and a value says its column", %{conn: conn} do
    row = "[data-testid=pieces-products-row]"
    view = open(conn)
    title = "[role=cell][class*='basis-[60%]']"
    assert has_element?(view, "#{row} #{title}", "Bud vase")
    assert has_element?(view, row, "On the shelf")
  end

  @tag :store
  test "the filters narrow, and nothing found clears them", %{conn: conn} do
    view = open(conn)
    form = element(view, "#pieces-products form[phx-change=filter]")
    render_change(form, %{"state" => "draft"})
    assert count(view, "pieces-products-row") == 2

    render_change(form, %{"q" => "no such thing"})
    assert words(view, "pieces-products-nothing-found") =~ "No product fits"
    click(view, "pieces-products-clear")
    assert count(view, "pieces-products-row") == 8

    view |> element("#pieces-products button", "Show more products") |> render_click()
    at_rest(view)
    assert count(view, "pieces-products-row") == 12
  end

  @tag :store
  test "picked rows get a bar that counts them, and unpicks them", %{conn: conn} do
    view = open(conn)
    refute has_element?(view, "[data-testid=pieces-products-picked]")

    for id <- ["product-0", "product-3"],
        do: view |> element("#pieces-products-select_row-#{id}") |> render_click()

    assert words(view, "pieces-products-picked") =~ "2 rows picked"
    click(view, "pieces-products-clear-picked")
    refute has_element?(view, "[data-testid=pieces-products-picked]")
  end

  @tag :store
  test "a column sorts, and says which way", %{conn: conn} do
    view = open(conn)
    view |> element("[data-testid=pieces-products-sort]", "On the shelf") |> render_click()

    assert has_element?(
             view,
             "#pieces-products [role=columnheader][aria-sort=ascending]",
             "On the shelf"
           )
  end

  @tag :store
  test "the gallery and the grid are looks of the same list", %{conn: conn} do
    view = open(conn)
    view |> element("[data-testid=pieces-products-switch] button", "Grid") |> render_click()
    assert count(view, "pieces-products-card") == 8
    assert words(view, "pieces-products-card") =~ "on the shelf"

    click(view, "pieces-products-edit-grid")
    assert has_element?(view, "[data-testid=pieces-products-grid]")
    click(view, "pieces-products-grid-cancel")
    refute has_element?(view, "[data-testid=pieces-products-grid]")
  end

  # A look's row takes the place of another's by its id, and the browser keeps the old one, emptied, when their
  # tags differ. The grid draws no streamed row.
  @tag :store
  test "every look a table can switch between draws its rows with one tag", %{conn: conn} do
    {:ok, modules} = :application.get_key(:mishka_commerce, :modules)

    looks =
      for resource <- modules,
          Spark.Dsl.is?(resource, Ash.Resource),
          MishkaGervaz.Resource in Spark.extensions(resource),
          %{presentation: %{switchable_templates: [_one, _two | _more] = looks}} <-
            [MishkaGervaz.Resource.Info.Table.config(resource)],
          look <- looks,
          look != EditGrid,
          do: look

    assert looks |> Enum.uniq() |> Enum.sort() == [Gallery, Lanes, MiniRows, Rows],
           "draw the new look here too: #{inspect(looks)}"

    view = open(conn)
    lists = Enum.flat_map(~w(pieces-products pieces-lanes pieces-mini), &tags(view, &1))
    view |> element("[data-testid=pieces-products-switch] button", "Grid") |> render_click()
    assert [_one_tag] = Enum.uniq(lists ++ tags(view, "pieces-products"))
  end

  defp tags(view, list) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("[data-testid=#{list}] [phx-update=stream] > *")
    |> LazyHTML.tag()
    |> tap(&assert(&1 != [], list))
  end

  @tag :store
  test "the edit grid keeps what fits, and says what does not beside its cell", %{conn: conn} do
    view = open(conn)
    click(view, "pieces-products-edit-grid")
    grid = element(view, "[data-testid=pieces-products-grid]")
    assert words(view, "pieces-products-grid-bar") =~ "Nothing changed yet"

    rows = %{"product-0" => %{"on_shelf" => "31", "price" => "none"}}
    render_change(grid, %{"rows" => rows})
    assert words(view, "pieces-products-grid-bar") =~ "2 cells changed"

    render_submit(grid, %{"rows" => rows})
    assert words(view, "pieces-products-cell-price-error") =~ "Write an amount"
    assert words(view, "pieces-products-grid-bar") =~ "1 cell changed"
    at_rest(view)

    assert has_element?(view, "[name='rows[product-0][on_shelf]'][value='31']")
    refute has_element?(view, "[data-testid=pieces-products-cell-on_shelf][data-changed]")
  end

  @tag :store
  test "a lane shows its own rows, each with its next step", %{conn: conn} do
    view = open(conn)
    lane = element(view, "[data-testid=pieces-lanes-lane]", "To send")
    render_click(lane)
    assert render(lane) =~ ~s(aria-pressed="true")
    refute words(view, "pieces-lanes") =~ "Pack it"

    assert words(view, "pieces-lanes-row") =~ "Mark as sent"

    view
    |> element("#pieces-lanes-rows > :first-child button[phx-value-event=next_step]")
    |> render_click()

    assert words(view, "pieces-heard") =~ ~s("step" => "send")
  end

  @tag :store
  test "a step moves with its arrow, and the first cannot go up", %{conn: conn} do
    view = open(conn)
    assert has_element?(view, "#pieces-lines-step-step-0 [data-testid=pieces-lines-up][disabled]")

    assert has_element?(
             view,
             "#pieces-lines-step-step-4 [data-testid=pieces-lines-down][disabled]"
           )

    view |> element("#pieces-lines-step-step-0 [data-testid=pieces-lines-down]") |> render_click()
    at_rest(view)
    assert has_element?(view, "#pieces-lines-step-step-1 [data-testid=pieces-lines-up][disabled]")
  end

  @tag :store
  test "a row's switch turns", %{conn: conn} do
    view = open(conn)
    switch = "#pieces-mails-row-mail-0 [role=switch]"
    assert has_element?(view, switch <> "[aria-checked=true]")
    view |> element(switch) |> render_click()
    at_rest(view)
    assert has_element?(view, switch <> "[aria-checked=false]")
  end

  describe "a saved view" do
    defp save(view, attrs, typed \\ "a") do
      view
      |> element("#pieces-products form[phx-change=filter]")
      |> render_change(%{"state" => "draft", "q" => typed})

      click(view, "commerce-pieces-view-save")
      view |> element("#commerce-saved-view form") |> render_submit(%{"form" => attrs})
      at_rest(view)
      view
    end

    @tag :store
    test "keeps the filters set now, and one press sets them again", %{conn: conn} do
      view = conn |> open() |> save(%{"name" => "Drafts with an a"})
      assert words(view, "commerce-pieces-views") =~ "Drafts with an a"
      rows = count(view, "pieces-products-row")

      again = open(conn)
      assert count(again, "pieces-products-row") == 8
      click(again, "commerce-pieces-view", "Drafts with an a")
      at_rest(again)
      assert count(again, "pieces-products-row") == rows

      assert has_element?(
               again,
               "[data-testid=commerce-pieces-view][aria-pressed=true]",
               "Drafts with an a"
             )

      click(again, "commerce-pieces-view-remove")
      refute words(again, "commerce-pieces-views") =~ "Drafts with an a"
    end

    @tag :store
    test "is seen by nobody else until it is shared", %{conn: conn, store: %{site: site}} do
      keeper = admin_conn(site, MishkaCommerce.Permissions.roles()[:shop_manager])
      packer = admin_conn(site, MishkaCommerce.Permissions.roles()[:packer])

      keeper |> open() |> save(%{"name" => "Mine", "scope" => "mine"})
      keeper |> open() |> save(%{"name" => "For all", "scope" => "store"}, "e")

      seen = packer |> open() |> words("commerce-pieces-views")
      assert seen =~ "For all"
      refute seen =~ "Mine"
      refute packer |> open() |> has_element?("[data-testid=commerce-pieces-view-remove]")
      refute conn |> open() |> words("commerce-pieces-views") =~ "Mine"
    end
  end
end
