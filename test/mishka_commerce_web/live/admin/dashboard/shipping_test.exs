# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.ShippingTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCommerce.Amount
  alias MishkaCommerce.{Delivery, Settings, Test}
  alias MishkaCommerce.Test.{Catalogue, World}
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

  defp change(view, window, values) do
    at_rest(view)
    view |> element("##{window} form") |> render_change(%{"form" => values})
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

  defp sells(store, called) do
    world = %{World.world() | here: :here, stores: %{here: store}}
    texts = [%{language: Catalogue.main(world), name: called}]
    Catalogue.live(world, :thing, texts: texts)
  end

  defp amounts(view, window) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("##{window} [data-role=commerce-price-steps] input[type=text]")
    |> LazyHTML.attribute("value")
  end

  defp at_home!(%{site: site, profile: profile}) do
    details = %{legal_name: "Kiln", address: "1 Main St", home_country: "US"}
    MishkaCommerce.update_store_profile!(profile, details, tenant: site.id, authorize?: false)
  end

  defp zone!(store, name, countries),
    do: MishkaCommerce.create_shipping_zone!(%{name: name, countries: countries}, by(store))

  defp usd(text), do: Amount.of("USD", text)

  defp rate!(store, zone, name, facts \\ %{}) do
    known = %{zone_id: zone.id, name: name, takes: "3 to 5 days", price: usd("6.00")}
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
      rate!(store, context.zone, "Post", %{free_from: usd("50.00")})
      far = zone!(store, "Far", ["FR", "BE"])
      rate!(store, far, "World post", %{price: usd("19.00")})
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
        "price" => "6.50"
      })

      assert said(view) =~ "Post is offered at the checkout now."
      assert [%{name: "Post"} = rate] = rates(store, zone)
      assert rate.price == usd("6.50")

      view
      |> element(
        "[data-testid='commerce-shipping-zones'] [data-testid='commerce-shipping-rate-edit-#{rate.id}']"
      )
      |> render_click()

      fill(view, "commerce-shipping-rate-edit", %{"name" => "Post", "price" => "7"})
      assert Enum.map(rates(store, zone), & &1.price) == [usd("7.00")]
      undo(view)
      assert Enum.map(rates(store, zone), & &1.price) == [usd("6.50")]
    end

    test "two amounts of the cart keep what is typed in them, and both are saved", context do
      %{store: store, zone: zone} = context
      view = open(context.keeper)
      press(view, "commerce-shipping-rate-new-open")

      typed = fn rows ->
        %{
          "zone_id" => zone.id,
          "kind" => "by_total",
          "name" => "Post",
          "takes" => "3 to 5 days",
          "price" => "9",
          "steps" => rows
        }
      end

      change = fn window, rows ->
        view |> element("##{window} form") |> render_change(%{"form" => typed.(rows)})
        at_rest(view)
      end

      row = &%{"from" => &1, "price" => &2}
      new = "commerce-shipping-rate-new"
      change.(new, %{"0" => row.("10", "3")})
      assert amounts(view, new) == ["10.00", "3.00"]
      change.(new, %{"0" => row.("10", "3"), "1" => row.("30", "2")})
      assert amounts(view, new) == ["10.00", "3.00", "30.00", "2.00"]
      fill(view, new, typed.(%{"0" => row.("10", "3"), "1" => row.("30", "2")}))

      assert [%{steps: steps} = rate] = rates(store, zone)

      assert Enum.map(steps, & &1["from"]) == [
               Amount.kept(usd("10.00")),
               Amount.kept(usd("30.00"))
             ]

      view
      |> element(
        "[data-testid='commerce-shipping-zones'] [data-testid='commerce-shipping-rate-edit-#{rate.id}']"
      )
      |> render_click()

      edit = "commerce-shipping-rate-edit"
      change.(edit, %{"0" => row.("10", "4"), "1" => row.("30", "2")})
      assert amounts(view, edit) == ["10.00", "4.00", "30.00", "2.00"]
    end

    test "a wrong price for each kg left behind stops no rate by the cart, and is there again after the switch back",
         context do
      %{store: store, zone: zone} = context
      view = open(context.keeper)
      press(view, "commerce-shipping-rate-new-open")
      new = "commerce-shipping-rate-new"
      typed = %{"zone_id" => zone.id, "name" => "Post", "takes" => "3 days", "price" => "9"}
      change(view, new, Map.put(typed, "kind", "standard"))
      change(view, new, %{"per_kg" => "-3"})
      change(view, new, %{"kind" => "by_total"})
      fill(view, new, %{"name" => ""})
      assert rates(store, zone) == []
      change(view, new, %{"kind" => "standard"})
      assert has_element?(view, "##{new} [name='form[per_kg]'][value='-3']")
      change(view, new, %{"kind" => "by_total"})
      step = %{"from" => "50", "price" => "4"}
      fill(view, new, %{"name" => "Post", "steps" => %{"0" => step}})
      assert [%{kind: "by_total", price: price, per_kg: per_kg}] = rates(store, zone)
      assert price == usd("9.00")
      assert Money.zero?(per_kg)
    end

    test "Undo of a rate that somebody saved again leaves theirs alone", context do
      %{store: store, zone: zone} = context
      rate = rate!(store, zone, "Post")
      view = open(context.keeper)

      view
      |> element(
        "[data-testid='commerce-shipping-zones'] [data-testid='commerce-shipping-rate-edit-#{rate.id}']"
      )
      |> render_click()

      fill(view, "commerce-shipping-rate-edit", %{"name" => "Letter", "price" => "6"})
      [mine] = rates(store, zone)
      MishkaCommerce.update_shipping_rate!(mine, %{price: usd("12.00")}, by(store))
      at_rest(view)
      undo(view)
      assert said(view) =~ "Somebody changed it after you"
      assert [%{name: "Letter", price: price}] = rates(store, zone)
      assert price == usd("12.00")
    end

    test "a zone that comes back without a country says which", %{store: store} = context do
      zone = zone!(store, "Far", ["FR", "BE"])
      MishkaCommerce.remove_shipping_zone!(zone, by(store))
      MishkaCommerce.take_country_in!(context.zone, "BE", by(store))
      view = open(context.keeper, "#{@path}?deleted=#{zone.id}")
      undo(view)
      assert said(view) =~ "Far is back, without Belgium"
      assert [%{countries: ["FR"]}] = zones(store, "Far")
    end

    test "a search for a country of another zone says where it is", context do
      view = open(context.keeper)
      press(view, "commerce-shipping-zone-new-open")

      view
      |> element("#commerce-shipping-zone-new form")
      |> render_change(%{"form" => %{"countries_search" => "united sta"}})

      at_rest(view)
      window = view |> element("#commerce-shipping-zone-new") |> render() |> unmarked()
      assert window =~ "United States is in Home. Move it on the page of a zone."
      refute window =~ "No country is called that"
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
      assert has_element?(view, "[data-role=gervaz-toast] button", "Undo")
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

    test "a wrong distance left behind stops no delivery by postcodes, and is there again after the switch back",
         %{store: store} = context do
      view = open(context.keeper)
      press(view, "commerce-shipping-local-open")
      form = "commerce-shipping-local"
      change(view, form, %{"by" => "distance"})
      change(view, form, %{"distance" => "500", "price" => "4"})
      change(view, form, %{"by" => "postcode"})
      fill(view, form, %{"postcodes" => "97201", "price" => "-1"})
      assert MishkaCommerce.local_delivery!(by(store)) == nil
      change(view, form, %{"by" => "distance"})
      assert has_element?(view, "##{form} [name='form[distance]'][value='500']")
      change(view, form, %{"by" => "postcode"})
      fill(view, form, %{"postcodes" => "97201", "price" => "4"})

      assert %{by: :postcode, postcodes: ["97201"], distance: nil} =
               MishkaCommerce.local_delivery!(by(store))
    end

    test "local delivery is set up, and taken off and on by its switch",
         %{store: store} = context do
      view = open(context.keeper)
      assert words(view, "commerce-shipping-local-state") =~ "Not set up"
      press(view, "commerce-shipping-local-open")

      fill(view, "commerce-shipping-local", %{
        "by" => "postcode",
        "postcodes" => "97201, 97202",
        "price" => "4",
        "smallest" => "0",
        "arrives" => "same"
      })

      assert %{postcodes: ["97201", "97202"], price: price, offered: true} =
               MishkaCommerce.local_delivery!(by(store))

      assert price == usd("4.00")

      assert words(view, "commerce-shipping-local-facts") =~ "$4.00"
      undo(view)
      assert %{offered: false} = MishkaCommerce.local_delivery!(by(store))
      press(view, "commerce-shipping-switch-local")
      press(view, "commerce-shipping-local-open")
      fill(view, "commerce-shipping-local", %{"by" => "postcode", "price" => "7"})
      assert MishkaCommerce.local_delivery!(by(store)).price == usd("7.00")
      view |> element("[data-role=gervaz-toast]:last-child button", "Undo") |> render_click()
      at_rest(view)

      assert %{price: back, postcodes: ["97201", "97202"]} =
               MishkaCommerce.local_delivery!(by(store))

      assert back == usd("4.00")

      press(view, "commerce-shipping-switch-local")
      assert %{offered: false} = MishkaCommerce.local_delivery!(by(store))
      press(view, "commerce-shipping-switch-local")
      assert %{offered: true} = MishkaCommerce.local_delivery!(by(store))
    end
  end

  test "local delivery by a distance that nothing measures says so", %{store: store} = context do
    MishkaCommerce.create_local_delivery!(%{by: :distance, distance: 5}, by(store))
    view = open(context.keeper)
    assert has_element?(view, "[data-testid=commerce-shipping-local-unmeasured]")
    assert words(view, "commerce-shipping-try-left-out") =~ "nothing measured how far"
  end

  describe "products with no weight" do
    test "are named where a price goes by the weight, and in a cart to try", context do
      %{store: store, zone: zone} = context
      world = sells(store, "Moss Mug")
      view = open(context.keeper)
      refute has_element?(view, "[data-testid=commerce-shipping-weightless]")

      rate!(store, zone, "Post", %{per_kg: usd("2.00")})
      at_rest(view)
      assert words(view, "commerce-shipping-weightless") =~ "1 product has no weight"
      assert words(view, "commerce-shipping-weightless") =~ "Moss Mug"
      edit = "/products/#{World.thing(world, :thing).id}/edit?at=weight"
      assert has_element?(view, "[data-testid=commerce-shipping-weightless] a[href$='#{edit}']")
      assert words(view, "commerce-shipping-try-weightless") =~ "With no weight: Moss Mug."

      assert words(view, "commerce-shipping-try-left-out") =~
               "something in the cart has no weight"

      refute has_element?(view, "[data-testid=commerce-shipping-try-offer]")
      assert {:unweighed, %{count: 1}} = Delivery.ready(store.site.id)
    end
  end

  describe "try a cart" do
    defp places(view, place) do
      view
      |> element("[data-testid=commerce-shipping-try-place] form")
      |> render_change(%{"form" => place, "_target" => ["form", "postcode"]})

      at_rest(view)
    end

    test "goes to any country and postcode", %{store: store, zone: zone} = context do
      rate!(store, zone, "Post")
      zone!(store, "Everywhere", ["*"]) |> then(&rate!(store, &1, "World post"))

      MishkaCommerce.create_local_delivery!(
        %{postcodes: ["97214"], price: usd("4.00")},
        by(store)
      )

      view = open(context.keeper)
      assert has_element?(view, "[data-testid=commerce-shipping-try-ask-postcode]")

      places(view, %{"country" => "US", "postcode" => "97214"})
      assert words(view, "commerce-shipping-try-answer") =~ "Local delivery"
      refute has_element?(view, "[data-testid=commerce-shipping-try-left-out]")
      refute has_element?(view, "[data-testid=commerce-shipping-try-ask-postcode]")

      places(view, %{"country" => "US", "postcode" => "10001"})
      assert words(view, "commerce-shipping-try-left-out") =~ "outside its area"

      places(view, %{"country" => "NP", "postcode" => ""})
      assert words(view, "commerce-shipping-try-offer") =~ "World post"
      press(view, "commerce-shipping-try-country-US")
      assert words(view, "commerce-shipping-try-answer") =~ "Zone: Home."
    end

    test "shows what the checkout would, for a country and a size", context do
      %{store: store, zone: zone} = context
      rate!(store, zone, "Post", %{per_kg: usd("2.00")})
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
