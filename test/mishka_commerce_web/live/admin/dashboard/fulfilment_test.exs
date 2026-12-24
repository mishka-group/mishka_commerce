# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.FulfilmentTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Assertions, only: [assert_refused: 2]
  import MishkaCommerce.Test.{Delivery, Parcels, Sales}
  import MishkaCommerce.Test.Stock, only: [stocked: 3]
  import MishkaCommerce.Test.World, only: [person: 2, person: 3]

  alias MishkaCommerce.{Amount, Mail, Orders}
  alias MishkaCommerce.Delivery.{Shipment, ToSend}
  alias MishkaCommerce.Orders.{OrderList, Paying}
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.{Catalogue, Pay, World}
  alias MishkaCommerceWeb.Parts.Delivery.ParcelWords

  @moduletag :store
  @path "/admin/dashboard/commerce/fulfilment"
  @hands ["admin:dashboard:commerce:delivery"]
  @packer ["admin:dashboard:commerce:order_move", "admin:dashboard:commerce:order" | @hands]
  @place %{name: "Mara Voss", line1: "214 Alder Street", city: "Portland", country: "US"}
  @pickup %{
    key: "pickup:0190a5b0-0000-7000-8000-000000000001",
    kind: "pickup",
    name: "Pick up",
    pickup_point_id: "0190a5b0-0000-7000-8000-000000000001",
    pickup: %{name: "The shop"}
  }

  setup %{store: store} do
    {:ok, world} = World.builder(%{here: :shop, stores: %{shop: store}})

    %{
      world:
        world
        |> person(:owner)
        |> Catalogue.live(:mug)
        |> Catalogue.live(:bowl)
        |> stocked(:mug, 10)
        |> stocked(:bowl, 10)
        |> person(:packer)
    }
  end

  defp open(site, names \\ @packer, query \\ "") do
    {:ok, view, _html} = live(admin_conn(site, names), @path <> query)
    at_rest(view)
    view
  end

  defp lane(view, name) do
    view
    |> element(
      "[data-testid=commerce-fulfilment-lanes] [data-testid=commerce-fulfilment-lane]",
      lane_name(name)
    )
    |> render_click()

    at_rest(view)
  end

  defp lane_name(name), do: MishkaCommerceWeb.Parts.Delivery.Lane.label(name)

  defp next(view, world, name) do
    id = World.thing(world, name).id
    view |> element("[id$='#{id}'] button[phx-value-event=next_step]") |> render_click()
    at_rest(view)
  end

  defp press(view, control) do
    view |> element("[data-testid=commerce-fulfilment-#{control}]") |> render_click()
    at_rest(view)
  end

  defp yes(view) do
    view |> element("[data-role=gervaz-question] form") |> render_submit(%{})
    at_rest(view)
  end

  defp fill(view, window, values) do
    view |> element("#commerce-fulfilment-#{window} form") |> render_submit(%{"form" => values})
    at_rest(view)
  end

  defp silent(world) do
    {:ok, _off} =
      Mail.Templates.switch("shipped", false, tenant: World.site_id(world), authorize?: false)

    world
  end

  test "a day's order goes from the shelf to the courier with a press each", context do
    %{site: site, world: world} = context
    world = world |> silent() |> bought(:sale, mug: 2)
    view = open(site)
    assert render(view) =~ "Mara Voss"
    next(view, world, :sale)
    fill(view, "pack", %{})
    assert now(world, :sale).stage == :packed

    lane(view, "waits")
    next(view, world, :sale)
    assert now(world, :sale).stage == :shipped

    lane(view, "road")
    next(view, world, :sale)
    assert now(world, :sale).stage == :delivered
    assert [%{state: :delivered}] = parcels(world, :sale)
  end

  test "fewer pieces make a parcel of a part, and the rest stays to pack", context do
    %{site: site, world: world} = context
    world = bought(world, :sale, mug: 3)
    [%{id: line}] = now(world, :sale).lines
    view = open(site)
    next(view, world, :sale)
    fill(view, "pack", %{"units" => %{line => "2"}})
    assert shown(view) =~ "1 item left"
    assert [%{lines: [%{quantity: 2}]}] = parcels(world, :sale)
    assert now(world, :sale).stage == :paid

    next(view, world, :sale)

    assert fill(view, "pack", %{"units" => %{line => "9"}}) =~
             "Somebody packed a part of this meanwhile"

    assert length(parcels(world, :sale)) == 1
  end

  test "who only packs sees no price, no email, no phone and no button of an order", context do
    %{site: site, world: world} = context

    world =
      world
      |> bought(:sale, [mug: 1],
        ship_to: Map.put(@place, :phone, "+1 555 0100"),
        email: "mara@example.com"
      )

    %{total: total} = now(world, :sale)
    view = open(site, @hands)
    page = render(view)
    assert page =~ "Mara Voss"
    assert page =~ "Portland"

    for secret <- [Amount.words(total), "mara@example.com", "555 0100"],
        do: refute(page =~ secret)

    order =
      Ash.get!(ToSend, World.thing(world, :sale).id, World.as(person(world, :hands, @hands)))

    kept = order |> Ash.load!(:to_pack, authorize?: false) |> Map.get(:to_pack) |> inspect()
    refute kept =~ "555 0100"
    refute kept =~ "mara@example.com"
  end

  test "the lanes and the page Orders show the same orders", context do
    %{site: site, world: world} = context

    world =
      world
      |> bought(:new, mug: 1)
      |> bought(:unpaid, [mug: 1], paid: false)
      |> bought(:held, mug: 1)
      |> bought(:packed, mug: 1)
      |> packs(:one, :packed)
      |> bought(:gone, mug: 1)
      |> packs(:two, :gone)
      |> does(:hand_over, :two)

    MishkaCommerce.hold_order!(World.thing(world, :held), "Wait", World.as(world))
    user = %{World.person(world) | site_id: site.id}
    counts = ToSend.counts(user)
    assert %{"pack" => 1, "waits" => 1, "road" => 1, "hold" => 1, "there" => 0} = counts

    for {lane, tab} <- [
          {"pack", "to_ship"},
          {"waits", "packed"},
          {"road", "on_its_way"},
          {"hold", "on_hold"}
        ] do
      orders =
        Orders.Order
        |> Ash.Query.do_filter(OrderList.under(tab))
        |> Ash.count!(tenant: site.id, authorize?: false)

      assert counts[lane] == orders, lane
    end

    view = open(site)
    for name <- [:unpaid, :held], do: refute(shown(view) =~ World.thing(world, name).number)
    assert lane(view, "hold") =~ World.thing(world, :held).number
    refute has_element?(view, "button[phx-value-event=next_step]")
    lane(view, "waits")
    assert shown(view) =~ World.thing(world, :packed).number
    assert shown(view) =~ "no tracking number"
    refute shown(view) =~ "left"
  end

  test "an order whose money all went back is not sent, and who packs reads why", context do
    %{site: site, world: world} = context
    world = world |> bought(:new, mug: 1) |> bought(:packed, mug: 1) |> packs(:one, :packed)
    tenant = [tenant: site.id]

    for name <- [:new, :packed],
        do: Ash.Seed.update!(now(world, name), %{payment_state: :refunded}, tenant)

    assert %{"pack" => 0, "waits" => 0, "hold" => 1} =
             ToSend.counts(%{World.person(world) | site_id: site.id})

    view = open(site)
    refute shown(view) =~ World.thing(world, :new).number
    lane(view, "hold")
    assert shown(view) =~ World.thing(world, :packed).number
    assert shown(view) =~ "nothing of it is to be sent"
    refute has_element?(view, "button[phx-value-event=next_step]")

    world |> does(:hand_over, :one) |> assert_refused("nothing of it is to be sent")

    {:ok, page, _html} = live(admin_conn(site, @packer), ParcelWords.path(parcel(world, :one)))
    assert render(page) =~ "All the money of the order went back"
    refute has_element?(page, "[data-testid=commerce-parcel-next]")
    assert has_element?(page, "[data-testid=commerce-parcel-open]")
  end

  test "all of them are packed and handed over at once, and what is fetched is left out",
       context do
    %{site: site, world: world} = context

    world =
      world
      |> silent()
      |> bought(:one, mug: 1)
      |> bought(:two, bowl: 1)
      |> bought(:fetched, [mug: 1], delivery: @pickup)

    view = open(site)
    press(view, "pack-all")
    yes(view)

    assert [:packed, :packed, :paid] =
             for(name <- [:one, :two, :fetched], do: now(world, name).stage)

    page = press(view, "hand-over")
    assert page =~ "2 parcels are with the courier."

    assert [:shipped, :shipped, :paid] =
             for(name <- [:one, :two, :fetched], do: now(world, name).stage)

    view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
    at_rest(view)
    assert [:packed, :packed] = for(name <- [:one, :two], do: now(world, name).stage)
  end

  test "once the buyers are written to, it asks first and offers no undo", context do
    %{site: site, world: world} = context
    world = world |> bought(:sale, mug: 1) |> packs(:one, :sale)
    view = open(site, @packer)
    page = press(view, "hand-over")
    assert page =~ "cannot be taken back"
    assert now(world, :sale).stage == :packed
    yes(view)
    assert now(world, :sale).stage == :shipped
    refute has_element?(view, "[data-role=gervaz-toast] button", "Undo")
  end

  test "one the buyer fetches is handed over with the code of their email", context do
    %{site: site, world: world} = context
    world = world |> bought(:sale, [mug: 1], delivery: @pickup) |> packs(:one, :sale)
    %{code: code} = parcel(world, :one)
    wrong = if code == "0000", do: "1111", else: "0000"
    view = open(site)
    lane(view, "waits")
    next(view, world, :sale)
    assert fill(view, "fetch", %{"code" => wrong}) =~ "not the code"
    refute render(view) =~ code
    fill(view, "fetch", %{"code" => code})
    assert now(world, :sale).stage == :delivered
  end

  if Pay.by_hand?() do
    test "who hands a pickup over reads that its money is still to take, and no amount",
         context do
      %{site: site, world: world} = context

      world =
        world
        |> Pay.connected("offline", mode: :live)
        |> Test.Orders.real()
        |> bought(:owes, [mug: 1], delivery: @pickup, paid: false)

      {:ok, _order} = Paying.by_hand(now(world, :owes), "offline:pay_at_pickup")
      world = packs(world, :one, :owes)
      view = open(site, @hands)
      lane(view, "waits")
      assert next(view, world, :owes) =~ "Take the money first"

      {:ok, view, _html} = live(admin_conn(site, @hands), one_path(world))
      assert at_rest(view) =~ "Take the money first"
      refute render(view) =~ "10.00"
    end
  end

  if Pay.by_hand?() do
    defp owed(world) do
      world =
        world
        |> Pay.connected("offline", mode: :live)
        |> Test.Orders.real()
        |> bought(:owes, [mug: 1], delivery: @pickup, paid: false)

      {:ok, _order} = Paying.by_hand(now(world, :owes), "offline:pay_at_pickup")
      packs(world, :one, :owes)
    end

    test "the money of a pickup is written down as it is handed over", context do
      %{site: site, world: world} = context
      world = owed(world)
      view = open(site, ["admin:dashboard:commerce:payment" | @packer])
      lane(view, "waits")
      next(view, world, :owes)
      assert fill(view, "fetch", %{"known" => "true"}) =~ "Say whether you have the money"
      assert now(world, :owes).stage == :packed

      fill(view, "fetch", %{"known" => "true", "money" => "have"})
      assert %{stage: :delivered, payment_state: :paid} = now(world, :owes)
    end

    test "a pickup handed over unpaid says that its money is still to come", context do
      %{site: site, world: world} = context
      world = owed(world)
      view = open(site, @hands)
      lane(view, "waits")
      next(view, world, :owes)
      refute has_element?(view, "#commerce-fulfilment-fetch input[value=have]")
      fill(view, "fetch", %{"known" => "true", "money" => "later"})
      assert %{stage: :delivered, payment_state: :on_delivery} = now(world, :owes)

      {:ok, view, _html} =
        live(
          admin_conn(site, ["admin:dashboard:commerce:payment" | @packer]),
          "/admin/dashboard/commerce/orders/" <> World.thing(world, :owes).id
        )

      page = at_rest(view)
      assert page =~ "Not paid yet"
      refute page =~ "Nothing is left to do"
      refute page =~ "Paid, so it goes on"
      assert page =~ "The money came"
    end
  end

  test "one that is paid asks the counter for no money", context do
    %{site: site, world: world} = context
    world = world |> bought(:sale, [mug: 1], delivery: @pickup) |> packs(:one, :sale)
    {:ok, view, _html} = live(admin_conn(site, @hands), one_path(world))
    refute at_rest(view) =~ "Take the money"
  end

  defp one_path(world),
    do: "/admin/dashboard/commerce/shipments/" <> World.thing(world, :one).id

  test "it opens the first lane that has work, and the one to pack when none has", context do
    %{site: site, world: world} = context
    view = open(site)
    assert lit(view) =~ lane_name("pack")
    bought(world, :sale, [mug: 1], delivery: @pickup) |> packs(:one, :sale)
    assert lit(open(site)) =~ lane_name("waits")
  end

  defp lit(view) do
    view
    |> element("[data-testid=commerce-fulfilment-lane][aria-pressed=true]")
    |> render()
  end

  test "the pick list has each variant once, for all that is to pack", context do
    %{site: site, world: world} = context
    world = world |> bought(:one, mug: 2) |> bought(:two, mug: 1, bowl: 4)
    view = open(site, @packer, "?view=list")
    rows = view |> render() |> text_of("[data-testid=commerce-pick-list-row]")
    assert [bowl, mug] = rows
    assert bowl =~ "4" and bowl =~ "1 order"
    assert mug =~ "3" and mug =~ "2 orders"
    paper = site |> admin_conn(@hands) |> get(@path <> "/list") |> html_response(200)
    assert paper =~ "Pick list"
    assert paper =~ "mug"
    refute paper =~ World.thing(world, :one).number
  end

  test "somebody without the permission is not let in, and a store never sees another's",
       context do
    %{site: site, world: world} = context

    assert {:error, _sent_away} =
             live(admin_conn(site, ["admin:dashboard:commerce:order"]), @path)

    world =
      world
      |> World.store(:moss)
      |> person(:owner)
      |> Catalogue.live(:vase)
      |> stocked(:vase, 3)
      |> person(:packer)
      |> bought(:theirs, vase: 1)
      |> packs(:theirs_too, :theirs)

    refute open(site) |> lane("waits") =~ World.thing(world, :theirs).number
    id = World.thing(world, :theirs_too).id
    assert Shipment |> Ash.get(id, tenant: site.id, authorize?: false) |> elem(0) == :error
    conn = admin_conn(site, @hands)

    assert_raise MishkaCmsCore.ErrorsExceptions.NotFoundError, fn ->
      get(conn, MishkaCommerceWeb.ParcelPaperController.path([id]))
    end
  end

  test "a store with a step of its own picks first", context do
    %{site: site, world: world} = context

    MishkaCommerce.add_flow_step!(
      %{name: "Picked", who: "warehouse", target_hours: 4, after: "paid"},
      World.as(person(world, :owner))
    )

    world = bought(world, :sale, mug: 1)
    view = open(site)
    page = lane(view, "pick")
    assert page =~ World.thing(world, :sale).number
    next(view, world, :sale)
    assert lane(view, "pack") =~ World.thing(world, :sale).number
    assert now(world, :sale).stage == :paid
  end

  test "the switches are those of the store", context do
    %{site: site, world: world} = context
    _world = courier(world, fn _request -> {:ok, []} end)
    view = open(site, ["admin:dashboard:commerce:*"])
    press(view, "switch-slip_with_label")
    assert MishkaCommerce.Delivery.on?(:slip_with_label, site.id)
    press(view, "switch-mails")
    {:ok, kind} = Mail.Kind.fetch("shipped", site.id)
    refute Mail.Templates.on?(kind, Mail.Templates.of("shipped", site.id))
  end

  defp shown(view),
    do:
      view
      |> render()
      |> text_of("[data-testid=commerce-fulfilment-page]")
      |> Enum.join(" ")
      |> String.replace(["\u2068", "\u2069"], "")

  defp text_of(html, selector) do
    html
    |> LazyHTML.from_document()
    |> LazyHTML.query(selector)
    |> Enum.map(&(&1 |> LazyHTML.text() |> squish()))
  end

  defp squish(text), do: text |> String.split() |> Enum.join(" ")
end
