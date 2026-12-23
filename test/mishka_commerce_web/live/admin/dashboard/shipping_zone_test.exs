# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.ShippingZoneTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Test

  @moduletag :store
  @path "/admin/dashboard/commerce/shipping"
  @keeper ["admin:dashboard:commerce:delivery"]

  defp by(store), do: [tenant: store.site.id, actor: Test.actor(store, @keeper)]

  defp open(conn, %{id: id}) do
    {:ok, view, _html} = live(conn, "#{@path}/zones/#{id}")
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

  defp country(view, code, in?) do
    render_click(view, "zone_country", %{"id" => code, "in" => in?})
    at_rest(view)
  end

  defp fill(view, window, values) do
    at_rest(view)
    view |> element("##{window} form") |> render_submit(%{"form" => values})
    at_rest(view)
  end

  defp agree(view), do: view |> element("[data-role=gervaz-question] form") |> render_submit()

  defp undo(view) do
    view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
    at_rest(view)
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

  defp now(store, %{id: id}) do
    load = [load: [:countries, :offered_count, :rates]]
    MishkaCommerce.get_shipping_zone!(id, load ++ by(store))
  end

  setup %{site: site, store: store} = context do
    zone = zone!(store, "Europe", ["FR", "BE"])
    Map.merge(context, %{keeper: admin_conn(site, @keeper), zone: zone})
  end

  test "who may not keep the delivery sees no page", %{site: site, zone: zone} do
    conn = admin_conn(site, ["admin:dashboard:commerce:product"])
    assert {:error, {kind, _to}} = live(conn, "#{@path}/zones/#{zone.id}")
    assert kind in [:redirect, :live_redirect]
  end

  test "a zone of another store, a deleted one and a made up id are not here", context do
    other = Test.store()
    theirs = zone!(other, "Theirs", ["FR"])
    MishkaCommerce.remove_shipping_zone!(context.zone, by(context.store))

    for id <- [theirs.id, context.zone.id, Ecto.UUID.generate(), "zone"] do
      assert has_element?(open(context.keeper, %{id: id}), "[data-testid=commerce-zone-not-here]")
    end
  end

  test "a master on All stores works in the zone's own store", %{conn: conn} = context do
    rate!(context.store, context.zone, "Post")
    view = open(conn, context.zone)
    assert words(view, "commerce-zone-rates-card") =~ "Post"
    country(view, "ES", true)
    assert "ES" in now(context.store, context.zone).countries
  end

  test "the first rate is the one that is picked, and another can be put there", context do
    %{store: store, zone: zone} = context
    rate!(store, zone, "Post")
    fast = rate!(store, zone, "Fast", %{price: usd("19.00")})
    view = open(context.keeper, zone)
    assert words(view, "commerce-zone-stat-cheapest") =~ "$6.00"
    row(view, "rate_first", fast)
    assert ["Fast", "Post"] = names(store, zone)
    undo(view)
    assert ["Post", "Fast"] = names(store, zone)
  end

  test "the cheapest is the lowest price of any cart, and what a small one pays", context do
    %{store: store, zone: zone} = context
    steps = [%{"from" => Amount.kept(usd("50.00")), "price" => Amount.kept(usd("3.00"))}]
    rate!(store, zone, "Post")
    by_cart = %{kind: "by_total", price: usd("9.00"), steps: steps}
    rate!(store, zone, "By cart", by_cart)

    cheapest = context.keeper |> open(zone) |> words("commerce-zone-stat-cheapest")
    assert cheapest =~ "$3.00"
    assert cheapest =~ "from a cart of $50.00, a small one pays from $6.00"

    free = [%{"from" => Amount.kept(usd("80.00")), "price" => Amount.kept(usd("0.00"))}]
    rate!(store, zone, "Then free", %{by_cart | steps: free})
    view = open(context.keeper, zone)
    assert words(view, "commerce-zone-stat-cheapest") =~ "Free"
    assert words(view, "commerce-zone-stat-free") =~ "$80.00"
  end

  test "deleting the only rate says what that means", %{store: store, zone: zone} = context do
    rate = rate!(store, zone, "Post")
    view = open(context.keeper, zone)
    row(view, "rate_ask_remove", rate)
    assert unmarked(render(view)) =~ "It is the only rate on offer in the zone"
    agree(view)
    at_rest(view)
    assert words(view, "commerce-zone-no-rate") =~ "cannot finish the checkout"
    undo(view)
    assert ["Post"] = names(store, zone)
  end

  test "a country is let out, taken in and moved, and Undo puts it back", context do
    %{store: store, zone: zone} = context
    other = zone!(store, "North", ["SE", "NO"])
    view = open(context.keeper, zone)

    view
    |> element("[data-testid='commerce-zone-countries'] [phx-click*='\"FR\"']")
    |> render_click()

    at_rest(view)
    assert ["BE"] = now(store, zone).countries
    country(view, "SE", true)
    assert Enum.sort(now(store, zone).countries) == ["BE", "SE"]
    assert now(store, other).countries == ["NO"]
    view |> element("[data-role=gervaz-toast]:last-child button", "Undo") |> render_click()
    at_rest(view)
    assert Enum.sort(now(store, other).countries) == ["NO", "SE"]
  end

  test "a zone is paused after a question and delivers again", context do
    %{store: store, zone: zone} = context
    view = open(context.keeper, zone)
    press(view, "commerce-zone-pause")
    assert unmarked(render(view)) =~ "Pause Europe?"
    agree(view)
    at_rest(view)
    assert now(store, zone).paused
    assert words(view, "commerce-zone-paused") =~ "none of its rates is offered"
    press(view, "commerce-zone-resume")
    refute now(store, zone).paused
  end

  test "pausing the home zone says that what needs no courier goes on", context do
    at_home!(context.store)
    home = zone!(context.store, "Home", ["US"])
    MishkaCommerce.create_local_delivery!(%{postcodes: ["97214"]}, by(context.store))
    view = open(context.keeper, home)
    press(view, "commerce-zone-pause")
    assert unmarked(render(view)) =~ "What you do without a courier goes on."
    agree(view)
    at_rest(view)
    assert words(view, "commerce-zone-paused") =~ "is still offered to buyers there"
  end

  test "a zone gets another name", %{store: store, zone: zone} = context do
    view = open(context.keeper, zone)
    press(view, "commerce-zone-rename-open")
    fill(view, "commerce-zone-rename", %{"name" => "The neighbours"})
    assert now(store, zone).name == "The neighbours"
    undo(view)
    assert now(store, zone).name == "Europe"
  end

  test "deleting a zone goes back to Shipping, where it can be undone", context do
    %{store: store, zone: zone} = context
    view = open(context.keeper, zone)
    press(view, "commerce-zone-remove")
    agree(view)
    {path, _flash} = assert_redirect(view)
    assert path =~ "deleted=#{zone.id}"
    assert now(store, zone).removed_at
  end

  test "a page whose zone is deleted elsewhere says so", %{store: store, zone: zone} = context do
    view = open(context.keeper, zone)
    MishkaCommerce.remove_shipping_zone!(zone, by(store))
    at_rest(view)
    assert has_element?(view, "[data-testid=commerce-zone-not-here]")
  end

  test "pickup and local delivery stand on the page of the home zone alone", context do
    refute has_element?(open(context.keeper, context.zone), "[data-testid=commerce-zone-near]")
    at_home!(context.store)
    home = zone!(context.store, "Home", ["US"])
    assert has_element?(open(context.keeper, home), "[data-testid=commerce-zone-near]")
  end

  defp names(store, zone),
    do:
      store
      |> now(zone)
      |> Map.fetch!(:rates)
      |> Enum.sort_by(& &1.position)
      |> Enum.map(& &1.name)
end
