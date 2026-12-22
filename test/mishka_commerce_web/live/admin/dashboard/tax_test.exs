# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.TaxTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Pay, only: [bank: 1, made_up: 2]

  alias MishkaCommerce.{Settings, Test}
  alias MishkaCommerce.Test.Hooks

  @moduletag :store
  @path "/admin/dashboard/commerce/tax"
  @keeper ["admin:dashboard:commerce:payment"]

  setup %{store: store} do
    bank(nil)

    MishkaCommerce.connect_provider!(
      %{provider: "stripe", mode: :test, test_keys: made_up("stripe", :test)},
      scope(store)
    )

    :ok
  end

  defp scope(%{site: site} = store), do: [tenant: site.id, actor: Test.actor(store, @keeper)]

  defp opened(site, names \\ @keeper) do
    {:ok, view, _html} = live(admin_conn(site, names), @path)
    settled(view)
    view
  end

  defp settled(view) do
    Enum.each(1..2, fn _read ->
      render(view)
      render_async(view, 5_000)
    end)
  end

  defp place!(store, country \\ "DE"),
    do: MishkaCommerce.collect_tax!(%{country: country}, scope(store))

  test "a place is added at the tax service, and stopped after a question", %{
    site: site,
    store: store
  } do
    view = opened(site)
    assert words(view, "commerce-tax-stat-places") =~ "0"
    assert words(view, "commerce-tax-test") =~ "test mode"

    view |> element("[data-testid=commerce-tax-collect-open]") |> render_click()
    settled(view)

    view
    |> element("#commerce-tax-collect form")
    |> render_submit(%{"form" => %{"country" => "DE", "tax_number" => "DE 123"}})

    settled(view)

    assert [%{country: "DE", tax_number: "DE 123"} = place] =
             MishkaCommerce.tax_places!(:test, scope(store))

    assert words(view, "commerce-tax-places-card") =~ "Germany"

    send(view.pid, {:row_action, "tax_stop", %{"id" => place.id}})
    assert unmarked(render(view)) =~ "Stop collecting tax in Germany?"
    view |> element("[data-role=gervaz-question] form") |> render_submit()
    settled(view)
    assert MishkaCommerce.tax_places!(:test, scope(store)) == []
  end

  test "a cart is tried at the service, on a press alone", %{site: site, store: store} do
    place = place!(store)
    view = opened(site)
    refute has_element?(view, "[data-testid=commerce-tax-answer-total]")
    view |> element("[data-testid='commerce-tax-try-place-#{place.id}']") |> render_click()
    settled(view)
    assert words(view, "commerce-tax-answer-tax") =~ "$2.40"
    assert words(view, "commerce-tax-answer-total") =~ "$24.00"
  end

  test "where the tax stands is a switch of the store", %{site: site} do
    Settings.get("commerce.tax.in_prices", site.id)
    view = opened(site)
    view |> element("[data-testid=commerce-tax-in-prices-in]") |> render_click()
    settled(view)
    assert Settings.get("commerce.tax.in_prices", site.id)
    assert words(view, "commerce-tax-stat-prices") =~ "With tax"
    view |> element("[data-testid=commerce-tax-ask-business]") |> render_click()
    settled(view)
    assert Settings.get("commerce.tax.ask_business", site.id)
  end

  test "buyers and products are counted only for who may read them", %{site: site} do
    refute has_element?(opened(site), "[data-testid=commerce-tax-kinds]")
    refute has_element?(opened(site), "[data-testid=commerce-tax-untaxed]")
    owner = opened(site, ["admin:dashboard:commerce:*"])
    assert words(owner, "commerce-tax-kind-standard") =~ "0 products"
    assert words(owner, "commerce-tax-untaxed") =~ "No buyer"
  end

  test "a plugin's part stands with the business buyers", %{site: site, store: store} do
    refute has_element?(opened(site), "[data-testid='test.tax_buyers']")
    Test.plug_in(store, Hooks.TaxBuyers)
    assert words(opened(site), "test.tax_buyers") =~ "about the store"
  end

  test "a store with no tax service is told what to do", %{site: site, store: store} do
    connection = MishkaCommerce.pay_connection!("stripe", scope(store))
    MishkaCommerce.disconnect_provider!(connection, scope(store))
    view = opened(site)
    assert words(view, "commerce-tax-off") =~ "Connect a payment provider"
    refute has_element?(view, "[data-testid=commerce-tax-collect-open]")
  end
end
