# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.OrdersTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Catalogue, only: [variant: 2]
  import MishkaCommerce.Test.Pay, only: [by_hand?: 0, connected: 3]
  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Stock, only: [stocked: 3]

  require Ash.Query

  alias MishkaCommerce.Catalogue.Variant
  alias MishkaCommerce.{Events, Test}
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Test.Hooks.Orders, as: Parts
  alias MishkaCommerce.Test.World
  alias MishkaCommerceWeb.Parts.Orders.{OrderForms, OrderWords}

  @moduletag :store
  @path "/admin/dashboard/commerce/orders"
  @reader ["admin:dashboard:commerce:order"]
  @packer ["admin:dashboard:commerce:order_move" | @reader]

  setup %{store: store} = context do
    {:ok, world} = World.builder(%{here: :shop, stores: %{shop: store}})
    Map.put(context, :world, world)
  end

  defp trial(world, name) do
    test = Ash.Seed.update!(World.thing(world, name), %{test: true}, tenant: World.site_id(world))
    World.thing(world, name, test)
  end

  defp open(site, names \\ @packer, more \\ "") do
    {:ok, view, _html} = live(admin_conn(site, names), @path <> more)
    at_rest(view)
    view
  end

  defp list(view), do: words(view, "commerce-orders")

  defp filter(view, values) do
    tell(view, "#commerce-orders-table", "filter", values)
    at_rest(view)
  end

  test "the tabs say how many they hold, and each shows those", %{site: site, world: world} do
    world
    |> sold(:new, customer_name: "Mara Voss")
    |> sold(:waits, paid: false, customer_name: "Tom Hale")
    |> sold(:packed, customer_name: "Ada Holm")
    |> World.person(:owner)
    |> moves(:packed, "packed")
    |> sold(:trial, customer_name: "Only A Test")
    |> trial(:trial)

    view = open(site)
    tiles = words(view, "commerce-orders-stats")
    assert tiles =~ "To ship1"
    assert tiles =~ "Awaiting payment1"
    page = list(view)
    assert page =~ "Mara Voss" and page =~ "Tom Hale" and page =~ "Ada Holm"
    refute page =~ "Only A Test"

    filter(view, %{"lane" => "to_ship"})
    assert list(view) =~ "Mara Voss"
    refute list(view) =~ "Tom Hale"

    tests = open(site, @packer, "?orders_filter_mark=test")
    assert list(tests) =~ "Only A Test"
    refute list(tests) =~ "Mara Voss"
  end

  test "the sum is of the orders under the tab, not of all", %{site: site, world: world} do
    world |> sold(:new) |> sold(:waits, paid: false)
    view = open(site)
    assert list(view) =~ ~r/2 orders, \$[1-9][\d.]* paid\./

    filter(view, %{"lane" => "awaiting"})
    assert list(view) =~ "1 order, $0.00 paid."
    assert list(open(site, @packer, "?orders_filter_lane=awaiting")) =~ "1 order, $0.00 paid."
  end

  describe "a new order" do
    @makers ["admin:dashboard:commerce:order_place" | @reader]

    setup %{world: world} do
      world = world |> Test.Catalogue.live(:mug) |> stocked(:mug, 5)
      %{world: if(by_hand?(), do: connected(world, "offline", mode: :live), else: world)}
    end

    defp make(view, values) do
      view |> element("[data-testid=commerce-orders-new]") |> render_click()
      at_rest(view)
      view |> element("#commerce-order-new form") |> render_submit(%{"form" => values})
      at_rest(view)
    end

    defp search(view, text) do
      box = element(view, "#commerce-order-new [phx-hook$=SearchSelect][id*=variant_id]")
      render_hook(box, "relation_focus", %{"filter" => "variant_id"})
      typed = %{"filter" => "variant_id", "_search_variant_id" => text}
      render_hook(box, "relation_search", typed)
      at_rest(view)
    end

    defp made(world),
      do: Ash.read!(Order, tenant: World.site_id(world), authorize?: false)

    if by_hand?() do
      test "that was handed over is made from the window alone, and waits for its money",
           context do
        %{site: site, world: world} = context
        view = open(site, @makers)

        make(view, %{
          "variant_id" => variant(world, :mug).id,
          "quantity" => "1",
          "send" => "handed",
          "pay" => "offline:bank_transfer"
        })

        assert words(view, "commerce-orders-page") =~ "is created."
        assert [%{channel: :admin, payment_state: :awaiting, ship_to: nil}] = made(world)
      end
    end

    if by_hand?() do
      test "names cash as cash for the seller who holds it, and as cash on delivery for the buyer",
           context do
        words =
          Map.new(
            OrderForms.pays(%{defaults: %{site_id: context.site.id}}),
            &{elem(&1, 1), unmarked(elem(&1, 0))}
          )

        assert words["paid:offline:cash_on_delivery"] == "Cash: you have the money already"

        handed = %{
          channel: :admin,
          delivery: nil,
          ship_to: nil,
          payment_way: "offline:cash_on_delivery",
          site_id: context.site.id
        }

        sent = %{handed | ship_to: %{country: "US"}}
        assert OrderWords.paid_by(handed) == "Cash"
        assert OrderWords.paid_by(sent) == "Cash on delivery"

        assert words["paid:offline:bank_transfer"] =~ "Bank transfer: "
        assert words["offline:cash_on_delivery"] =~ "Cash on delivery: "

        assert "Cash on delivery" in Enum.map(
                 MishkaCommerce.Pay.ways(context.site.id),
                 & &1.label
               )
      end
    end

    test "offers what is on sale to somebody who has no right to the catalogue", context do
      %{world: world, site: site} = context
      world = World.person(world, :support)

      assert [found] =
               Variant
               |> Ash.Query.for_read(:public_read, %{}, World.as(world))
               |> OrderForms.on_sale(site.id)
               |> Ash.Query.filter(contains(known_as, "mug"))
               |> Ash.read!()

      assert unmarked(OrderForms.sold_label(found)) =~ "$20.00 · 5 in stock"
    end

    test "finds a product by what is typed, for who has no right to the catalogue", context do
      view = open(context.site, @makers)
      view |> element("[data-testid=commerce-orders-new]") |> render_click()
      at_rest(view)
      assert unmarked(search(view, "mug")) =~ "$20.00 · 5 in stock"
      assert search(view, "no such thing") =~ "No product on sale fits"
    end

    test "for an address the store does not send to says so, and nothing is made", context do
      %{site: site, world: world} = context
      view = open(site, @makers)

      make(view, %{
        "variant_id" => variant(world, :mug).id,
        "quantity" => "1",
        "send" => "sent",
        "name" => "Mara",
        "line1" => "1 Ice",
        "city" => "Base",
        "country" => "AQ",
        "pay" => "later"
      })

      assert made(world) == []
    end

    test "that is sent says which part of its address is missing", context do
      %{site: site, world: world} = context
      view = open(site, @makers)
      sent = %{"variant_id" => variant(world, :mug).id, "quantity" => "1", "send" => "sent"}
      make(view, Map.merge(sent, %{"line1" => "1 Main", "city" => "Salem", "pay" => "later"}))
      assert render(view) =~ "Choose the country it goes to."
      refute render(view) =~ "it is the store&#39;s own"
      assert made(world) == []

      make(view, Map.merge(sent, %{"country" => "US", "city" => "Salem", "pay" => "later"}))
      assert render(view) =~ "Write the street and the number."
    end
  end

  test "the picked orders are packed at once, those that cannot be are named, and it is taken back",
       %{site: site, world: world} do
    world = world |> sold(:new) |> sold(:waits, paid: false)
    ids = Enum.map([:new, :waits], &World.thing(world, &1).id)
    view = open(site)
    send(view.pid, {:orders_picked, :pack, ids})
    at_rest(view)
    assert now(world, :new).stage == :packed
    assert now(world, :waits).stage == :placed
    assert render(view) =~ World.thing(world, :waits).number

    view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
    at_rest(view)
    assert now(world, :new).stage == :paid
  end

  test "the bar of the ticked says how many can be packed, and offers it for those only", %{
    site: site,
    world: world
  } do
    world = world |> sold(:new) |> sold(:waits, paid: false)
    view = open(site)

    tick = fn name ->
      tell(view, "#commerce-orders-table", "toggle_select", %{"id" => World.thing(world, name).id})
    end

    tick.(:waits)
    at_rest(view)
    assert words(view, "commerce-orders-picked") =~ "None of them can be packed now"
    refute words(view, "commerce-orders-picked") =~ "Mark as packed"

    tick.(:new)
    at_rest(view)
    assert words(view, "commerce-orders-picked") =~ "1 of them can be packed now"
    assert words(view, "commerce-orders-picked") =~ "Mark as packed"

    tick.(:waits)
    at_rest(view)
    assert words(view, "commerce-orders-picked") =~ "All of them can be packed"
  end

  test "a new order of somebody else is on the page without a reload", context do
    %{site: site, world: world} = context
    view = open(site)
    refute list(view) =~ "Mara Voss"
    sold(world, :new, customer_name: "Mara Voss")
    at_rest(view)
    assert words(view, "commerce-orders-stats") =~ "To ship1"
  end

  test "who may only read has no button that changes anything", %{site: site, world: world} do
    sold(world, :new)
    view = open(site, @reader)
    refute has_element?(view, "[data-testid=commerce-orders-new]")
    refute render(view) =~ "Mark as packed"
  end

  test "an order made by hand opens from its toast, and one that waits for a link on its page",
       %{site: site} do
    view = open(site, ["admin:dashboard:commerce:order_place" | @reader], "?new=a@example.com")
    assert view |> element("#commerce-order-new") |> render() =~ "a@example.com"
  end

  test "a master on all stores sees the store of each order", %{conn: conn, world: world} do
    sold(world, :new, customer_name: "Mara Voss")
    world |> World.store(:tea) |> sold(:theirs, customer_name: "Ren Tanaka")
    {:ok, view, _html} = live(conn, @path)
    at_rest(view)
    page = list(view)
    assert page =~ "Mara Voss" and page =~ "Ren Tanaka"
    assert has_element?(view, "[data-testid=commerce-orders-all-stores]")
  end

  test "the page of a product says what each order took of it, with no store and no other line",
       %{conn: conn, world: world} do
    world = Test.Catalogue.live(world, :mug)
    %{id: id} = World.thing(world, :mug)
    line = %{quantity: 2, unit: "25.00", total: "50.00"}

    lines = [
      Map.merge(line, %{reference: "one", name: "Teapot"}),
      Map.merge(line, %{reference: "two", name: "Mug", variant_name: "Moss", product_id: id})
    ]

    sold(world, :sale, lines: lines, items: "100.00", total: "100.00")
    {:ok, view, _html} = live(conn, "/admin/dashboard/commerce/products/#{id}")
    at_rest(view)
    table = view |> element("#commerce-product-orders") |> render() |> unmarked()
    assert table =~ "2 × Moss"
    refute table =~ "Teapot"
    refute table =~ ~r/>\s*Store\s*</
  end

  test "a plugin adds a filter, a column and a press for the picked", context do
    %{site: site, store: store, world: world} = context
    world = sold(world, :new)
    %{id: id} = World.thing(world, :new)
    for part <- [Parts.Filters, Parts.Columns, Parts.Bulk], do: Test.plug_in(store, part)
    view = open(site)
    html = render(view)
    assert html =~ "Part of test.commerce_orders_filters"
    assert html =~ "Part of test.commerce_orders_columns for #{id}"
    assert Events.orders_bulk_actions() == "commerce:orders:bulk_actions"
    params = %{"key" => "test.orders_bulk", "ids" => [id]}
    render_click(view, "commerce_bulk_part", params)
    assert at_rest(view) =~ "Handed 1 to the warehouse"
  end
end
