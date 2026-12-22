# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.ShippingTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCommerce.{Delivery, Settings, Test}
  alias MyShop.FastPost

  @moduletag :store
  @path "/admin/dashboard/commerce/shipping"
  @keeper ["admin:dashboard:commerce:delivery"]

  defp by(store), do: [tenant: store.site.id, actor: Test.actor(store, @keeper)]

  defp open(conn, path \\ @path) do
    {:ok, view, _html} = live(conn, path)
    at_rest(view)
    view
  end

  defp press(view, testid) do
    view |> element("[data-testid='#{testid}']") |> render_click()
    at_rest(view)
  end

  defp row(view, event, %{id: id}) do
    send(view.pid, {:row_action, event, %{"id" => id}})
    at_rest(view)
  end

  defp fill(view, window, values) do
    at_rest(view)
    view |> element("##{window} form") |> render_submit(%{"form" => values})
    at_rest(view)
  end

  defp agree(view) do
    view |> element("[data-role=gervaz-question] form") |> render_submit()
    at_rest(view)
  end

  defp undo(view) do
    view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
    at_rest(view)
  end

  defp said(view) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("[data-role=gervaz-toast]")
    |> LazyHTML.text()
    |> unmarked()
  end

  defp at_home!(%{site: site, profile: profile}) do
    details = %{legal_name: "Kiln", address: "1 Main St", home_country: "US"}
    MishkaCommerce.update_store_profile!(profile, details, tenant: site.id, authorize?: false)
  end

  defp zone!(store, name, countries),
    do: MishkaCommerce.create_shipping_zone!(%{name: name, countries: countries}, by(store))

  defp rate!(store, zone, name, facts \\ %{}) do
    known = %{zone_id: zone.id, name: name, takes: "3 to 5 days", price_minor: 600}
    MishkaCommerce.create_shipping_rate!(Map.merge(known, facts), by(store))
  end

  setup %{site: site, store: store} = context do
    at_home!(store)
    zone = zone!(store, "Home", ["US"])
    Map.merge(context, %{keeper: admin_conn(site, @keeper), zone: zone})
  end

  describe "who may" do
    test "an admin without the permission sees no page", %{site: site} do
      conn = admin_conn(site, ["admin:dashboard:commerce:product"])
      assert {:error, {kind, _to}} = live(conn, @path)
      assert kind in [:redirect, :live_redirect]
    end

    test "a master on All stores picks the store first", %{conn: conn} do
      {:ok, view, _html} = live(conn, @path)
      assert has_element?(view, "#commerce-shipping-store-pick")
      refute has_element?(view, "[data-testid=commerce-shipping-stats]")
    end
  end

  test "a store that did not say its country is told to", %{site: site, keeper: keeper} do
    refute has_element?(open(keeper), "[data-testid=commerce-shipping-no-home]")
    profile = MishkaCommerce.store_profile!(tenant: site.id, authorize?: false)
    nowhere = [tenant: site.id, authorize?: false]
    MishkaCommerce.update_store_profile!(profile, %{home_country: nil}, nowhere)
    assert has_element?(open(keeper), "[data-testid=commerce-shipping-no-home]")
  end

  describe "zones and rates" do
    test "a store sees its zones, what is offered and what buyers pay",
         %{store: store} = context do
      rate!(store, context.zone, "Post", %{free_from_minor: 5_000})
      far = zone!(store, "Far", ["FR", "BE"])
      rate!(store, far, "World post", %{price_minor: 1_900})
      view = open(context.keeper)
      assert words(view, "commerce-shipping-stat-zones") =~ "2"
      assert words(view, "commerce-shipping-stat-countries") =~ "3"
      assert words(view, "commerce-shipping-stat-free") =~ "$50.00"
      assert words(view, "commerce-shipping-zones") =~ "World post"
      assert words(view, "commerce-shipping-scope") =~ "2 rates offered to buyers in 3 countries"
    end

    test "a new zone is made of countries that are free", %{store: store} = context do
      view = open(context.keeper)
      press(view, "commerce-shipping-zone-new-open")
      fill(view, "commerce-shipping-zone-new", %{"name" => "France", "countries" => ["FR"]})
      assert [%{countries: ["FR"]}] = zones(store, "France")
      assert said(view) =~ "France is made. Add a rate so buyers there can check out."
    end

    test "a rate is added to the zone it was pressed on, changed, and changed back", context do
      %{store: store, zone: zone} = context
      view = open(context.keeper)
      render_click(view, "zone_add_rate", %{"id" => zone.id})

      fill(view, "commerce-shipping-rate-new", %{
        "zone_id" => zone.id,
        "kind" => "standard",
        "name" => "Post",
        "takes" => "3 to 5 days",
        "price_minor" => "6.50"
      })

      assert said(view) =~ "Post is offered at the checkout now."
      assert [%{name: "Post", price_minor: 650} = rate] = rates(store, zone)

      view
      |> element(
        "[data-testid='commerce-shipping-zones'] [data-testid='commerce-shipping-rate-edit-#{rate.id}']"
      )
      |> render_click()

      fill(view, "commerce-shipping-rate-edit", %{"name" => "Post", "price_minor" => "7"})
      assert [%{price_minor: 700}] = rates(store, zone)
      undo(view)
      assert [%{price_minor: 650}] = rates(store, zone)
    end

    test "a rate is taken off the checkout, and Undo puts it back", context do
      %{store: store, zone: zone} = context
      rate = rate!(store, zone, "Post")
      view = open(context.keeper)
      render_click(view, "rate_withhold", %{"id" => rate.id})
      at_rest(view)
      assert [%{offered: false}] = rates(store, zone)
      assert said(view) =~ "Post is no longer offered at the checkout."
      undo(view)
      assert [%{offered: true}] = rates(store, zone)
    end

    test "a rate of another store cannot be pressed", context do
      other = Test.store()
      rate = rate!(other, zone!(other, "Theirs", ["FR"]), "Theirs")
      view = open(context.keeper)
      render_click(view, "rate_withhold", %{"id" => rate.id})
      at_rest(view)
      assert said(view) =~ "This is gone."
      assert [%{offered: true}] = rates(other, %{id: rate.zone_id})
    end

    test "what another person saves shows on an open page", context do
      view = open(context.keeper)
      rate!(context.store, context.zone, "Saved elsewhere")
      at_rest(view)
      assert words(view, "commerce-shipping-zones") =~ "Saved elsewhere"
    end

    test "a zone that was just deleted comes back with Undo", %{store: store} = context do
      zone = zone!(store, "Far", ["FR"])
      MishkaCommerce.remove_shipping_zone!(zone, by(store))
      view = open(context.keeper, "#{@path}?deleted=#{zone.id}")
      assert said(view) =~ "Far is deleted, with its rates."
      undo(view)
      assert [%{countries: ["FR"]}] = zones(store, "Far")
    end

    test "the countries in no zone are listed, with a way to a zone for them", context do
      view = open(context.keeper)
      press(view, "commerce-shipping-gap-open")
      assert words(view, "commerce-shipping-gap-countries") =~ "France"
      press(view, "commerce-shipping-gap-zone")
      assert has_element?(view, "#commerce-shipping-zone-new form")
    end
  end

  describe "near the shop" do
    test "the only pickup place stays, and one of two goes after a question",
         context do
      %{store: store, site: site} = context
      view = open(context.keeper)
      press(view, "commerce-shipping-place-new-open")

      fill(view, "commerce-shipping-place-new", %{
        "name" => "The shop",
        "address" => "1 Main Street",
        "hours" => "Mon to Fri"
      })

      assert [%{name: "The shop"} = place] = MishkaCommerce.list_pickup_points!(by(store))
      assert Delivery.on?(:pickup, site.id)

      row(view, "place_ask_remove", place)
      assert unmarked(render(view)) =~ "Remove The shop?"
      agree(view)
      assert [%{name: "The shop"}] = MishkaCommerce.list_pickup_points!(by(store))

      kiosk = %{name: "The kiosk", address: "2 Main Street", hours: "Every day"}
      MishkaCommerce.create_pickup_point!(kiosk, by(store))
      row(view, "place_ask_remove", place)
      agree(view)
      at_rest(view)
      assert [%{name: "The kiosk"}] = MishkaCommerce.list_pickup_points!(by(store))
      undo(view)
      assert [_kiosk, _shop] = MishkaCommerce.list_pickup_points!(by(store))
      press(view, "commerce-shipping-switch-pickup")
      refute Delivery.on?(:pickup, site.id)
    end

    test "local delivery is set up, and taken off and on by its switch",
         %{store: store} = context do
      view = open(context.keeper)
      assert words(view, "commerce-shipping-local-state") =~ "Not set up"
      press(view, "commerce-shipping-local-open")

      fill(view, "commerce-shipping-local", %{
        "by" => "postcode",
        "postcodes" => "97201, 97202",
        "price_minor" => "4",
        "from_minor" => "0",
        "arrives" => "same"
      })

      assert %{postcodes: ["97201", "97202"], price_minor: 400, offered: true} =
               MishkaCommerce.local_delivery!(by(store))

      assert words(view, "commerce-shipping-local-facts") =~ "$4.00"
      press(view, "commerce-shipping-switch-local")
      assert %{offered: false} = MishkaCommerce.local_delivery!(by(store))
      press(view, "commerce-shipping-switch-local")
      assert %{offered: true} = MishkaCommerce.local_delivery!(by(store))
    end
  end

  describe "try a cart" do
    test "shows what the checkout would, for a country and a size", context do
      %{store: store, zone: zone} = context
      rate!(store, zone, "Post", %{per_kg_minor: 200})
      view = open(context.keeper)
      assert words(view, "commerce-shipping-try-offer") =~ "$8.00"
      press(view, "commerce-shipping-try-size-small")
      assert words(view, "commerce-shipping-try-offer") =~ "$6.00"
    end

    test "says why a buyer cannot finish the checkout", context do
      view = open(context.keeper)
      assert words(view, "commerce-shipping-try-none") =~ "has no rate that is offered"
      press(view, "commerce-shipping-try-country-BR")
      assert words(view, "commerce-shipping-try-none") =~ "Brazil is in no zone."
    end

    test "a courier's prices are asked for only while the switch is on",
         %{store: store} = context do
      refute has_element?(
               open(context.keeper),
               "[data-testid=commerce-shipping-switch-live-prices]"
             )

      Test.plug_in(store, FastPost)
      view = open(context.keeper)
      assert words(view, "commerce-shipping-couriers-card") =~ "Fast Post"
      press(view, "commerce-shipping-switch-live-prices")
      assert Settings.get(Delivery.key(:live_prices), store.site.id)
      assert words(view, "commerce-shipping-try") =~ "Fast Post"
    end
  end

  test "a box is added, made the usual one, and Undo brings the first back", context do
    %{store: store} = context
    view = open(context.keeper)

    add = fn name, grams ->
      press(view, "commerce-shipping-box-new-open")
      facts = %{"name" => name, "size" => "20 x 15 x 10 cm", "weight_grams" => grams}
      fill(view, "commerce-shipping-box-new", facts)
    end

    add.("Small", "100")
    add.("Big", "400")
    assert [%{name: "Small"}] = usual(store)
    row(view, "box_usual", Enum.find(MishkaCommerce.list_boxes!(by(store)), &(&1.name == "Big")))
    assert [%{name: "Big"}] = usual(store)
    undo(view)
    assert [%{name: "Small"}] = usual(store)
  end

  test "what buyers are told is a switch each", %{site: site} = context do
    view = open(context.keeper)

    for switch <- [:show_takes, :same_day, :free_line] do
      before = Delivery.on?(switch, site.id)
      press(view, "commerce-shipping-switch-#{switch}")
      assert Delivery.on?(switch, site.id) != before
    end
  end

  defp usual(store), do: store |> by() |> MishkaCommerce.list_boxes!() |> Enum.filter(& &1.usual)

  defp zones(store, name) do
    ([load: [:countries]] ++ by(store))
    |> MishkaCommerce.list_shipping_zones!()
    |> Enum.filter(&(&1.name == name))
  end

  defp rates(store, %{id: id}),
    do: MishkaCommerce.list_shipping_rates!([query: [filter: [zone_id: id]]] ++ by(store))
end
