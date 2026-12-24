# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.ShipmentTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.{Delivery, Mail, Parcels, Sales}
  import MishkaCommerce.Test.Stock, only: [assert_stock: 3, stocked: 3]
  import MishkaCommerce.Test.Storefront, only: [shop_pages: 1]
  import MishkaCommerce.Test.World, only: [person: 2]

  alias MishkaCommerce.{Amount, Mail}
  alias MishkaCommerce.Io.{Run, Running}
  alias MishkaCommerce.Test.{Catalogue, Io, World}
  alias MishkaCommerceWeb.ParcelPaperController

  @moduletag :store
  @path "/admin/dashboard/commerce/shipments/"
  @hands ["admin:dashboard:commerce:delivery"]
  @owner ["admin:dashboard:commerce:*"]

  setup %{store: store} do
    {:ok, world} = World.builder(%{here: :shop, stores: %{shop: store}})

    {:ok, _off} =
      Mail.Templates.switch("shipped", false, tenant: store.site.id, authorize?: false)

    %{
      world:
        world |> person(:owner) |> Catalogue.live(:mug) |> stocked(:mug, 10) |> person(:packer)
    }
  end

  defp packed(world), do: world |> bought(:sale, mug: 1) |> packs(:parcel, :sale)

  defp open(site, world, names \\ @owner) do
    {:ok, view, _html} = live(admin_conn(site, names), @path <> World.thing(world, :parcel).id)
    at_rest(view)
    view
  end

  defp press(view, control) do
    view |> element("[data-testid=commerce-parcel-#{control}]") |> render_click()
    at_rest(view)
  end

  defp yes(view, reason \\ nil) do
    values = if reason, do: %{"reason" => reason}, else: %{}
    role = if reason, do: "admin-question", else: "gervaz-question"
    view |> element("[data-role=#{role}] form") |> render_submit(values)
    at_rest(view)
  end

  defp there?(view, control), do: has_element?(view, "[data-testid=commerce-parcel-#{control}]")

  defp offers do
    fn
      {:label, _wanted} ->
        {:ok, %{ref: "lb_1", number: "FP123", cost: Amount.of("USD", "7.10")}}

      {:paper, _parcel} ->
        {:ok, %{type: "application/pdf", body: "%PDF-1"}}

      {:scans, _parcel} ->
        {:ok, [%{key: "1", kind: :moving, at: DateTime.utc_now(), place: "Salem"}]}

      {:hear, _parcel, _message} ->
        :ok

      _request ->
        {:ok, [%{service: "ground", name: "Ground", price: Amount.of("USD", "7.10")}]}
    end
  end

  test "what happened is of this parcel alone, on the clock of the store", context do
    %{site: site, world: world} = context
    world = world |> packed() |> bought(:other, mug: 1) |> packs(:away, :other)
    %{packed_at: at, site_id: site_id} = parcel(world, :parcel)
    away = World.thing(world, :away).id

    Ash.Seed.seed!(
      MishkaCommerce.Delivery.TrackingEvent,
      %{shipment_id: away, kind: :lost, by: :system, at: at, site_id: site_id, key: "x"},
      tenant: site_id
    )

    MishkaCommerce.Store.StoreProfile
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> Ash.Seed.update!(%{time_zone: "Asia/Tokyo"}, tenant: site_id)

    page = unmarked(render(open(site, world)))
    assert has_element?(open(site, world), "#commerce-parcel-scans", "Packed")
    refute has_element?(open(site, world), "#commerce-parcel-scans", "Lost")
    tokyo = at |> DateTime.shift_zone!("Asia/Tokyo") |> MishkaCmsCore.Localized.datetime(:yMMMdHm)
    assert page =~ unmarked(tokyo)
  end

  test "a number typed by hand is on the parcel, then the courier has it, and the buyer",
       context do
    %{site: site, world: world} = context
    world = packed(world)
    view = open(site, world)
    assert render(view) =~ "214 Alder Street"

    press(view, "number")

    view
    |> element("#commerce-parcel-number form")
    |> render_submit(%{"form" => %{"tracking_number" => "AA 11 22", "carrier_name" => "Post"}})

    at_rest(view)
    assert %{tracking_number: "AA1122", carrier_name: "Post"} = parcel(world, :parcel)
    assert words(view, "commerce-parcel-next") == "Hand over to Post"
    press(view, "next")
    assert_parcel(world, :parcel, :on_its_way)
    assert words(view, "commerce-parcel-next") == "Mark as delivered"
    press(view, "next")
    yes(view)
    assert_parcel(world, :parcel, :delivered)
    refute there?(view, "next")
  end

  test "a label is bought after a question, printed, and the courier is asked for news",
       context do
    %{site: site, world: world} = context
    world = world |> courier(offers()) |> packed()
    view = open(site, world)
    press(view, "offers")
    assert words(view, "commerce-parcel-offer") =~ "7.10"
    press(view, "offer")
    yes(view)
    assert %{label_ref: "lb_1"} = parcel(world, :parcel)
    assert there?(view, "print")

    conn =
      site
      |> admin_conn(@hands)
      |> get(ParcelPaperController.label_path(World.thing(world, :parcel).id))

    assert response(conn, 200) == "%PDF-1"
    assert ["application/pdf" <> _rest] = Plug.Conn.get_resp_header(conn, "content-type")

    press(view, "next")
    assert press(view, "refresh") =~ "Salem"
  end

  test "who only packs sees where it goes and nothing of the money or of the buyer", context do
    %{site: site, world: world} = context
    world = world |> courier(offers()) |> packed()
    view = open(site, world, @hands)
    page = press(view, "offers")
    assert page =~ "Mara Voss"
    for secret <- ["7.10", "10.00", "mara@example.com"], do: refute(page =~ secret, secret)
    for control <- ["order", "buyer", "resend"], do: refute(there?(view, control), control)
  end

  test "it is opened again, and its pieces are to pack", context do
    %{site: site, world: world} = context
    world = packed(world)
    view = open(site, world)
    press(view, "open")
    yes(view)
    assert_parcel(world, :parcel, :opened)
    assert now(world, :sale).stage == :paid
  end

  test "a lost one is reported once, and its items go out again for nothing, which can be taken back",
       context do
    %{site: site, world: world} = context

    world =
      world
      |> bought(:sale, mug: 2)
      |> packs(:parcel, :sale)
      |> does(:hand_over, :parcel)

    view = open(site, world)
    press(view, "lost")
    yes(view)
    assert_parcel(world, :parcel, :lost)
    press(view, "report")
    yes(view, "The van burned")
    assert render(view) =~ "The van burned"
    refute there?(view, "report")

    press(view, "resend")
    yes(view)
    assert %{resent_order_id: "" <> id} = parcel(world, :parcel)
    again = now(world, %{id: id})
    assert Money.zero?(again.total)
    assert %{stage: :paid, state: :open, ship_to: %{"line1" => "214 Alder Street"}} = again
    assert [%{quantity: 2}] = again.lines
    refute there?(view, "resend")
    assert_stock(world, :mug, on_shelf: 8, held: 2)

    view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
    at_rest(view)
    assert now(world, %{id: id}).state == :ended
    assert there?(view, "resend")
    assert_stock(world, :mug, on_shelf: 8, held: 0)
  end

  test "the buyer is written to again, and their page is one press away", context do
    %{site: site, world: world} = context
    {:ok, _on} = Mail.Templates.switch("shipped", true, tenant: site.id, authorize?: false)

    world =
      world
      |> person(:owner)
      |> shop_pages()
      |> person(:packer)
      |> packed()
      |> does(:hand_over, :parcel)
      |> mails_go()

    view = open(site, world)
    assert there?(view, "view")
    press(view, "mail")
    assert length(letters(world, "shipped")) == 2
  end

  test "one that nobody heard of for days says so, and the courier is asked once", context do
    %{site: site, world: world} = context

    world =
      world
      |> courier(offers())
      |> packed()
      |> numbered(:parcel, "AB12")
      |> does(:hand_over, :parcel)

    earlier = DateTime.add(DateTime.utc_now(), -1, :hour)
    Ash.Seed.update!(parcel(world, :parcel), %{quiet_from: earlier}, tenant: site.id)
    view = open(site, world)
    assert there?(view, "late")
    press(view, "ask-courier")
    refute there?(view, "ask-courier")
    assert %{traced_at: %DateTime{}} = parcel(world, :parcel)
  end

  test "an address without a parcel says why", context do
    %{site: site, world: world} = context
    world = bought(world, :sale, mug: 1)
    conn = admin_conn(site, @owner)
    {:ok, _view, html} = live(conn, @path <> World.thing(world, :sale).id)
    assert html =~ "No parcel yet for"
    {:ok, _view, html} = live(conn, @path <> Ash.UUID.generate())
    assert html =~ "This parcel is not here"
    {:ok, _view, html} = live(conn, @path <> "nonsense")
    assert html =~ "This parcel is not here"
  end

  test "its papers have the address and the pieces, and no price", context do
    %{site: site, world: world} = context
    world = packed(world)

    paper =
      site
      |> admin_conn(@hands)
      |> get(ParcelPaperController.path([World.thing(world, :parcel).id]))
      |> html_response(200)

    assert paper =~ "214 Alder Street"
    assert paper =~ "mug"
    refute paper =~ "10.00"
    refute paper =~ "mara@example.com"
  end

  describe "the file" do
    test "has the parcel with its address and its things, and no postage for who only packs", %{
      site: site,
      world: world
    } do
      world = world |> courier(offers()) |> packed()
      view = open(site, world)
      press(view, "offers")
      press(view, "offer")
      yes(view)

      {owners, _view} = exported(site, world, @owner)
      {packers, view} = exported(site, world, @hands)

      for %{"order" => number, "tracking_number" => tracking, "things" => things} = row <-
            [owners, packers] do
        assert number == World.thing(world, :sale).number
        assert tracking == "FP123"
        assert things =~ " x 1"
        assert row["ship_city"] != ""
      end

      assert {owners["postage"], owners["currency"]} == {"7.10", "USD"}
      assert {packers["postage"], packers["currency"]} == {"", ""}
      assert has_element?(view, "[data-testid=commerce-io-download]")
    end

    defp exported(site, world, names) do
      conn = admin_conn(site, names)
      {:ok, view, _html} = live(conn, @path <> World.thing(world, :parcel).id)
      at_rest(view)
      view |> element("[data-testid=commerce-parcel-export]") |> render_click()
      {"/admin/dashboard/commerce/io/" <> id = path, _flash} = assert_redirect(view)
      run = Ash.get!(Run, id, tenant: site.id, authorize?: false)
      :ok = Running.go(run)
      {:ok, page, _html} = live(conn, path)
      assert [row] = run |> Io.text() |> Io.rows()
      {row, page}
    end
  end
end
