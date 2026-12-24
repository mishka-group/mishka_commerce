# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.OrderTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.World, only: [person: 2]

  alias MishkaCommerce.Catalogue.Look
  alias MishkaCommerce.Delivery.Follow
  alias MishkaCommerce.Orders.Paying
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.Hooks.Orders, as: Parts
  alias MishkaCommerce.Test.{Provider, World}

  @moduletag :store
  @path "/admin/dashboard/commerce/orders/"
  @reader ["admin:dashboard:commerce:order"]
  @packer ["admin:dashboard:commerce:order_move" | @reader]
  @owner ["admin:dashboard:commerce:*"]

  setup %{store: store} = context do
    {:ok, world} = World.builder(%{here: :shop, stores: %{shop: store}})
    Map.put(context, :world, world)
  end

  defp stripe(world), do: Test.Pay.connected(world, "stripe", mode: :live)

  defp trial(world, name) do
    test = Ash.Seed.update!(World.thing(world, name), %{test: true}, tenant: World.site_id(world))
    World.thing(world, name, test)
  end

  defp open(site, world, names \\ @owner) do
    {:ok, view, _html} = live(admin_conn(site, names), @path <> World.thing(world, :sale).id)
    at_rest(view)
    view
  end

  defp press(view, control) do
    view |> element("[data-testid=commerce-order-#{control}]") |> render_click()
    at_rest(view)
  end

  defp yes(view, reason \\ nil) do
    values = if reason, do: %{"reason" => reason}, else: %{}
    role = if reason, do: "admin-question", else: "gervaz-question"
    view |> element("[data-role=#{role}] form") |> render_submit(values)
    at_rest(view)
  end

  defp fill(view, window, values) do
    view |> element("#commerce-order-#{window} form") |> render_submit(%{"form" => values})
    at_rest(view)
  end

  defp of(world, name, params), do: Map.put(params, "order", World.thing(world, name).id)

  defp next(view), do: words(view, "commerce-order-next")
  defp there?(view, control), do: has_element?(view, "[data-testid=commerce-order-#{control}]")

  test "a line is drawn with the look it was sold with, and a photo of its own wins", context do
    %{site: site, world: world} = context
    line = %{quantity: 1, unit: "50.00", total: "50.00"}
    tile = %{from: "palette", color: "#123456", ink: "#ffffff", icon: "cup"}
    looks = [tile, %{tile | from: "photo"} |> Map.put(:photo, "/files/own.jpg")]

    lines =
      for {look, place} <- Enum.with_index(looks) do
        {:ok, look} = Look.builder(look)
        Map.merge(line, %{reference: "#{place}", name: "Mug #{place}", look: look})
      end

    world = sold(world, :sale, lines: lines, items: "100.00", total: "100.00")
    view = open(site, world)
    assert has_element?(view, "[data-testid=commerce-order-items] [style*='#123456']")
    assert has_element?(view, "[data-testid=commerce-order-items] img[src$='own.jpg']")
  end

  describe "from paid to delivered" do
    test "one button leads the way, and each press says what happened", context do
      %{site: site, world: world} = context
      world = sold(world, :sale, customer_name: "Mara Voss")
      view = open(site, world, @packer)
      assert next(view) == "Mark as packed"
      assert press(view, "next") =~ "packed"
      assert next(view) == "Mark as sent"
      press(view, "next")
      assert next(view) == "Mark as delivered"
      press(view, "next")
      assert now(world, :sale).stage == :shipped
      yes(view)
      assert %{state: :done, stage: :delivered} = now(world, :sale)
      refute there?(view, "next")
    end

    test "each parcel stands on it and leads to its page, for who may see parcels", context do
      %{site: site, world: world} = context
      world = sold(world, :sale, customer_name: "Mara Voss")
      view = open(site, world)
      refute there?(view, "parcels")
      press(view, "next")
      [%{id: id}] = Follow.parcels(World.thing(world, :sale).id, site.id)
      assert words(view, "commerce-order-parcels") =~ "Waits for the courier"
      assert has_element?(view, "[data-testid=commerce-order-parcels] a[href$='#{id}']")
      refute site |> open(world, @reader) |> there?("parcels")
    end

    test "an order that is picked up is made ready and handed over", context do
      %{site: site, world: world} = context
      point = Ash.UUID.generate()

      delivery = %{
        key: "pickup:" <> point,
        kind: "pickup",
        name: "Pick up at The studio",
        pickup_point_id: point,
        pickup: %{name: "The studio"}
      }

      world = sold(world, :sale, delivery: delivery)
      view = open(site, world, @packer)
      assert next(view) == "Ready for pickup"
      refute words(view, "commerce-order-steps") =~ "Shipped"
      press(view, "next")
      assert next(view) == "Handed over"
    end

    test "a step of the store's own is named on the order and in the list", context do
      %{site: site, world: world} = context
      wrapping = %{name: "Gift wrapping", who: "packing", target_hours: 12, after: "paid"}
      scope = [tenant: site.id, authorize?: false]
      step = MishkaCommerce.add_flow_step!(wrapping, scope)
      world = sold(world, :sale)
      :ok = MishkaCommerce.Orders.reached(World.thing(world, :sale).id, step.key, site.id)
      view = open(site, world, @reader)
      assert words(view, "commerce-order-delivery-pill") == "Gift wrapping"
      {:ok, list, _html} = live(admin_conn(site, @reader), @path)
      at_rest(list)
      assert words(list, "commerce-orders") =~ "Gift wrapping"
    end

    test "a step is taken back from the toast", %{site: site, world: world} do
      world = sold(world, :sale)
      view = open(site, world, @packer)
      press(view, "next")
      view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
      at_rest(view)
      assert now(world, :sale).stage == :paid
      assert next(view) == "Mark as packed"
    end

    test "there is no button while the money is not there", %{site: site, world: world} do
      view = open(site, sold(world, :sale, paid: false))
      refute there?(view, "next")
      assert there?(view, "banner-unpaid")
    end
  end

  describe "who may what" do
    test "a reader has no button that changes the order", %{site: site, world: world} do
      world = sold(world, :sale)
      view = open(site, world, @reader)

      for control <- ~w(next hold cancel refund change place-edit customer-open),
          do: refute(there?(view, control), control)

      for {event, params} <- [
            {"step", %{"to" => "packed"}},
            {"hold", %{"reason" => "no"}},
            {"cancel", %{"reason" => ""}},
            {"release", %{}}
          ],
          do: render_click(view, event, of(world, :sale, params))

      at_rest(view)
      assert %{stage: :paid, state: :open} = now(world, :sale)
    end

    test "an order of another store, one that never was and no id are the same", context do
      %{site: site, world: world} = context
      theirs = world |> World.store(:tea) |> sold(:sale, customer_name: "Ren Tanaka")

      for id <- [World.thing(theirs, :sale).id, Ash.UUID.generate(), "no-id"] do
        {:ok, view, _html} = live(admin_conn(site, @owner), @path <> id)
        assert words(view, "commerce-order-not-here") =~ "This order is not here"
        refute render(view) =~ "Ren Tanaka"
      end
    end
  end

  describe "two people at one order" do
    test "the page of the second shows what the first did, and its old press says so", context do
      %{site: site, world: world} = context
      world = sold(world, :sale)
      [one, two] = [open(site, world, @packer), open(site, world, @packer)]
      press(one, "next")
      at_rest(two)
      assert next(two) == "Mark as sent"

      assert render_click(two, "step", of(world, :sale, %{"to" => "packed"})) =~
               "Somebody was faster"

      assert now(world, :sale).stage == :packed

      assert [_only] =
               for(%{kind: :step, step_key: "packed"} = event <- history(world, :sale), do: event)
    end
  end

  describe "a press that carries another order" do
    test "does nothing, whatever it asks", %{site: site, world: world} do
      world = world |> sold(:older) |> sold(:sale)
      view = open(site, world)

      for {event, params} <- [
            {"step", %{"to" => "packed"}},
            {"ask_cancel", %{}},
            {"cancel", %{"reason" => "x", "how" => "refund", "money" => "$50.00"}},
            {"hold", %{"reason" => "x"}},
            {"ask_too_much", %{}},
            {"go_on", %{"reason" => "x"}}
          ],
          asked <- [of(world, :older, params), params] do
        assert render_click(view, event, asked) =~ "that button was of another order", event
        refute has_element?(view, "[data-role=admin-question]")
      end

      for name <- [:older, :sale],
          do: assert(%{state: :open, stage: :paid, refunded: "0.00"} = plain(now(world, name)))
    end

    test "a note is written on the order of the page, whatever was sent", context do
      world = context.world |> sold(:older) |> sold(:sale)
      view = open(context.site, world)
      older = World.thing(world, :older).id
      press(view, "note-add")

      render_submit(element(view, "#commerce-order-note form"), %{
        "form" => %{"words" => "Mine", "order_id" => older}
      })

      at_rest(view)
      assert Enum.any?(history(world, :sale), &(&1.words == "Mine"))
      refute Enum.any?(history(world, :older), &(&1.words == "Mine"))
    end

    test "a yes to a sum that is another by now is asked again", %{site: site, world: world} do
      world = sold(world, :sale, paid: false)
      view = open(site, world)
      press(view, "cancel")
      pay(world, World.thing(world, :sale), "50.00")
      at_rest(view)
      yes(view, "Out of clay")
      assert render(view) =~ "changed meanwhile"
      assert %{state: :open} = now(world, :sale)
    end
  end

  describe "the money" do
    test "that came for a canceled order waits here and goes back", context do
      %{site: site, world: world} = context
      world = world |> stripe() |> sold(:sale, paid: false)
      order = World.thing(world, :sale)
      payment = pay(world, order)
      ended = %{state: :ended, ended_at: DateTime.utc_now()}
      Ash.Seed.update!(order, ended, tenant: order.site_id)

      late = %{
        order_id: nil,
        late_order_id: order.id,
        needs: :order_ended,
        needs_since: DateTime.utc_now()
      }

      payment = Ash.Seed.update!(payment, late, tenant: order.site_id)
      view = open(site, world)
      assert words(view, "commerce-order-late") =~ "$50.00 came that this order does not need"
      refute render(view) =~ "Nothing is left to do"
      press(view, "give-back")
      yes(view)
      assert %{given_back_at: %DateTime{}} = given = Test.Shop.row(world, payment.provider_id)

      Ash.Seed.update!(given, %{give_back_trouble: :keys}, tenant: order.site_id)
      view = open(site, world)
      assert words(view, "commerce-order-late") =~ "Could not"
      assert words(view, "commerce-order-give-back") == "Try again"
      press(view, "give-back")
      yes(view)
      assert %{give_back_trouble: nil} = Test.Shop.row(world, payment.provider_id)
      refute there?(view, "give-back")
    end

    test "money the order has is never called too much", %{site: site, world: world} do
      world = world |> stripe() |> sold(:sale, paid: false)
      order = World.thing(world, :sale)
      payment = pay(world, order)

      Ash.Seed.update!(payment, %{needs: :not_from_shop}, tenant: order.site_id)
      refute there?(open(site, world), "late")

      Ash.Seed.update!(payment, %{needs: :money_gone}, tenant: order.site_id)
      view = open(site, world)
      assert words(view, "commerce-order-late") =~ "$50.00 of this order is gone"
      refute there?(view, "give-back")
    end

    test "a link for the rest is made and shown", %{site: site, world: world} do
      Provider.start()
      view = open(site, world |> stripe() |> sold(:sale, paid: false))
      press(view, "banner-payment_link")
      assert words(view, "commerce-order-link") =~ "http"
    end

    test "canceling a paid order says what goes back, and it goes", context do
      %{site: site, world: world} = context
      bank = Provider.start()

      world =
        world |> stripe() |> Test.Orders.real() |> person(:owner) |> sold(:sale, paid: false)

      order = now(world, :sale)

      {:ok, %{checkout: checkout}} =
        Test.Shop.rest(world, %{id: order.id, total: order.total})

      Test.Shop.paid(world, bank, checkout)
      Test.Shop.drives(world)
      assert %{payment_state: :paid} = now(world, :sale)
      view = open(site, world)
      assert words(view, "commerce-order-cancel") =~ "Cancel and refund"
      press(view, "cancel")
      assert render(view) =~ "$50.00"
      yes(view, "Out of clay")
      Test.Shop.drives(world)
      assert %{state: :ended, refunded: "50.00"} = plain(now(world, :sale))
    end

    test "a change says what it costs before it is made", %{site: site, world: world} do
      world = sold(world, :sale, paid: false)
      [line] = now(world, :sale).lines
      view = open(site, world)
      press(view, "change")
      box = element(view, "#commerce-order-change [phx-hook$=SearchSelect][id*=variant_id]")
      render_hook(box, "relation_focus", %{"filter" => "variant_id"})
      typed = %{"filter" => "variant_id", "_search_variant_id" => "no such thing"}
      render_hook(box, "relation_search", typed)
      assert at_rest(view) =~ "No product on sale fits"
      render_hook(box, "relation_search", %{typed | "_search_variant_id" => ""})
      fill(view, "change", %{"units" => %{line.id => "2"}})
      assert view |> element("[data-role=gervaz-question]") |> render() =~ "It costs"
      yes(view)
      assert [%{quantity: 2}] = now(world, :sale).lines
    end

    test "what is missing of a part payment is said, and a person lets it go on", context do
      %{site: site, world: world} = context
      world = sold(world, :sale, paid: false, costs: "50.00")
      pay(world, World.thing(world, :sale), "20.00")
      view = open(site, world)
      banner = words(view, "commerce-order-banner-part_paid")
      assert banner =~ "$30.00 of $50.00 is still to pay"
      assert banner =~ "Ask the buyer for it"
      refute banner =~ "link"
      refute there?(view, "next")
      press(view, "banner-ask_go_on")
      yes(view, "They pay at the shop")
      assert %{goes_on_unpaid_at: %DateTime{}} = now(world, :sale)
      assert next(view) == "Mark as packed"
      assert words(view, "commerce-order-history-card") =~ "They pay at the shop"
    end

    test "an unpaid order is canceled with one question", %{site: site, world: world} do
      world = sold(world, :sale, paid: false)
      view = open(site, world)
      press(view, "cancel")
      assert render(view) =~ "This cannot be taken back."
      yes(view, "Out of clay")
      assert %{state: :ended, end_reason: "Out of clay"} = now(world, :sale)
      assert words(view, "commerce-order-banner-ended") =~ "Out of clay"
      assert words(view, "commerce-order-delivery") =~ "Do not send it"
      refute has_element?(view, "[data-testid=commerce-order-slip]")
      refute words(view, "commerce-order-payment") =~ "Still to pay"
    end

    test "the page tells to pack only what may be packed", %{site: site, world: world} do
      waits = sold(world, :sale, paid: false)
      assert words(open(site, waits), "commerce-order-delivery") =~ "Do not pack it yet"

      paid = open(site, sold(world, :sale))
      assert words(paid, "commerce-order-delivery") =~ "Print the packing slip"
      press(paid, "next")
      assert words(paid, "commerce-order-delivery") =~ "It is packed"
    end

    test "a refund asks with its amount first", %{site: site, world: world} do
      world = sold(world, :sale)
      view = open(site, world)
      press(view, "refund")
      fill(view, "refund", %{"amount" => "10.00", "why" => "A chip"})
      assert view |> element("[data-role=gervaz-question]") |> render() =~ "$10.00"
      assert Money.zero?(now(world, :sale).refunded)
    end
  end

  describe "what the store keeps" do
    @taxed [items: "50.00", tax_total: "5.00", total: "55.00"]

    test "is without the tax it hands on", %{site: site, world: world} do
      kept = site |> open(sold(world, :sale, @taxed)) |> words("commerce-order-kept")
      assert kept =~ "Tax to hand on $5.00"
      assert kept =~ "The store keeps $50.00"
    end

    test "is not final while a part is still to pay", %{site: site, world: world} do
      world = sold(world, :sale, [paid: false] ++ @taxed)
      pay(world, World.thing(world, :sale), "22.00")
      kept = site |> open(world) |> words("commerce-order-kept")
      assert kept =~ "Tax to hand on $2.00"
      assert kept =~ "The store keeps so far $20.00"
    end
  end

  if Test.Pay.by_hand?() do
    test "money that went back is told by the page at once, before any job ran", context do
      %{site: site, world: world} = context

      world =
        world
        |> Test.Pay.connected("offline", mode: :live)
        |> Test.Orders.real()
        |> person(:owner)
        |> sold(:sale, costs: "28.00", paid: false)

      {:ok, order} = Paying.by_hand(now(world, :sale), "offline:bank_transfer")
      {:ok, _paid} = Paying.came(order, World.as(world))
      view = open(site, world)
      press(view, "refund")
      fill(view, "refund", %{"amount" => "28.00", "why" => "A chip"})
      yes(view)

      assert %{payment_state: :refunded} = now(world, :sale)
      assert words(view, "commerce-order-banner-refunded") =~ "All its money went back"
      refute render(view) =~ "Packing slip"
      refute there?(view, "hold")
      assert words(view, "commerce-order-delivery-pill") == "Nothing to send"
      page = render(view)
      assert page =~ "nothing of it is to be sent"
      refute page =~ "press the button"
      refute page =~ "To ship"
    end

    test "money taken by hand goes back in two parts, each said as what it was", context do
      %{site: site, world: world} = context

      world =
        world
        |> Test.Pay.connected("offline", mode: :live)
        |> Test.Orders.real()
        |> person(:owner)
        |> sold(:sale, costs: "28.00", paid: false)

      {:ok, order} = Paying.by_hand(now(world, :sale), "offline:bank_transfer")
      {:ok, _paid} = Paying.came(order, World.as(world))
      view = open(site, world)

      said =
        for amount <- ["10.00", "18.00"] do
          press(view, "refund")
          fill(view, "refund", %{"amount" => amount, "why" => "A chip"})
          yes(view)
          answer = render(view)
          Test.Shop.drives(world)
          answer
        end

      refute Enum.join(said) =~ "A card shows it"
      assert Enum.join(said) =~ "Hand it to the buyer yourself"
      assert %{payment_state: :refunded, refunded: "28.00"} = plain(now(world, :sale))
      assert words(view, "commerce-order-banner-refunded") =~ "All its money went back"
      history = words(view, "commerce-order-history-card")
      assert history =~ "$10.00 went back" and history =~ "$18.00 went back"
      refute history =~ "$28.00 went back"
    end
  end

  describe "hold and risk" do
    test "a hold says why, stops the order, and is released", %{site: site, world: world} do
      world = sold(world, :sale)
      view = open(site, world, @packer)
      press(view, "hold")
      yes(view, "Waits for Monday")
      assert words(view, "commerce-order-banner-held") =~ "Waits for Monday"
      assert next(view) == "Release the hold"
      press(view, "next")
      assert next(view) == "Mark as packed"
    end
  end

  describe "a risky payment" do
    test "is answered on the page, and packed then", %{site: site, world: world} do
      world = sold(world, :sale)
      Ash.Seed.update!(now(world, :sale), %{risk: :elevated}, tenant: World.site_id(world))
      view = open(site, world, @packer)
      press(view, "risk-fine")
      assert %{risk_answered_at: %DateTime{}} = now(world, :sale)
      refute there?(view, "risk-fine")
    end
  end

  describe "notes" do
    test "a note is in the list of notes", %{site: site, world: world} do
      view = open(site, sold(world, :sale))
      press(view, "note-add")
      fill(view, "note", %{"words" => "Gift wrap it"})
      assert words(view, "commerce-order-notes-card") =~ "Gift wrap it"
    end
  end

  test "a test order says so and is not to be sent", %{site: site, world: world} do
    view = open(site, world |> sold(:sale) |> trial(:sale))
    assert words(view, "commerce-order-test") =~ "Do not send it"
  end

  test "a plugin adds a part to every place, and papers", context do
    %{site: site, store: store, world: world} = context
    world = sold(world, :sale)
    Enum.each(Parts.all(), &Test.plug_in(store, &1))
    Test.plug_in(store, MyShop.GiftLetter)
    view = open(site, world)
    html = render(view)

    for place <- ~w(actions main timeline side risk) do
      assert html =~ "Part of test.commerce_order_#{place} for #{World.thing(world, :sale).id}"
    end

    assert words(view, "commerce-order-documents") =~ "Gift letter"
  end
end
