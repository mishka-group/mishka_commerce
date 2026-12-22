# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.SettingsTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCommerce.Test

  @moduletag :store
  @path "/admin/dashboard/commerce/settings"
  @keeper ["admin:dashboard:commerce:settings"]

  # A gervaz form reads its record in a task, and is drawn when that is done.
  defp form(view) do
    render_async(view, 2_000)
    element(view, "#commerce-settings-details form")
  end

  # A saved form tells the page, the page its section, and the section the toasts: each is a message
  # the page sends itself, and a render is answered after those sent before it.
  defp settled(view), do: Enum.each(1..3, fn _hop -> render(view) end)

  test "a store's keeper changes its legal name in the drawer, and the card says so", %{
    site: site,
    store: store
  } do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)

    assert words(view, "commerce-settings-scope") =~ "Everything here is of localhost only."
    assert words(view, "commerce-settings-details-legal-name") == "Not set"
    assert words(view, "commerce-settings-details-currency") == "USD"

    view |> element("[data-testid=commerce-settings-details-change]") |> render_click()

    view
    |> form()
    |> render_submit(%{
      "form" => %{"legal_name" => "Kiln and Co. Ltd", "address" => "14 Clay Street"}
    })

    settled(view)

    assert words(view, "commerce-settings-details-legal-name") == "Kiln and Co. Ltd"
    assert render(view) =~ "are saved."

    assert %{legal_name: "Kiln and Co. Ltd"} =
             MishkaCommerce.store_profile!(tenant: store.site.id, authorize?: false)
  end

  test "a form with no address is refused and says so", %{site: site} do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)
    view |> form() |> render_submit(%{"form" => %{"legal_name" => "Kiln", "address" => ""}})
    settled(view)
    assert words(view, "commerce-settings-details-legal-name") == "Not set"
  end

  test "a change made elsewhere shows without a reload", %{site: site, store: store} do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)

    MishkaCommerce.update_store_profile!(
      store.profile,
      %{legal_name: "New Ltd", address: "2 Side St"},
      actor: Test.actor(store, @keeper)
    )

    settled(view)

    assert words(view, "commerce-settings-details-legal-name") == "New Ltd"
  end

  test "a master on All stores is asked which store, and then sees that one's", %{
    conn: conn,
    site: site
  } do
    {:ok, view, _html} = live(conn, @path)
    assert has_element?(view, "[data-testid=commerce-settings-store-pick]")
    refute has_element?(view, "[data-testid=commerce-settings-details-card]")

    send(view.pid, {:store_picked, site.id})
    assert_redirect(view, @path)

    {:ok, view, _html} = live(conn, @path)
    assert has_element?(view, "[data-testid=commerce-settings-details-card]")

    view
    |> form()
    |> render_submit(%{"form" => %{"legal_name" => "By the master", "address" => "1 Main St"}})

    settled(view)

    assert words(view, "commerce-settings-details-legal-name") == "By the master"
  end

  test "who may not change the settings does not open them", %{site: site} do
    assert {:error, {:redirect, _elsewhere}} =
             live(admin_conn(site, ["admin:dashboard:commerce:order"]), @path)
  end
end
