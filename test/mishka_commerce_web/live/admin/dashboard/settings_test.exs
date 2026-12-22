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

  @card "[data-testid=commerce-settings-details-card]"

  # Opens the form as the button does. A gervaz form reads its record in a task, and is drawn when that
  # is done.
  defp opened(view) do
    view |> element("[data-testid=commerce-settings-details-change]") |> render_click()
    render_async(view, 2_000)
    view
  end

  defp form(view), do: element(view, "#commerce-settings-details form")

  defp typed(view, name) do
    view
    |> element("#commerce-settings-details form [name='form[#{name}]']")
    |> render()
    |> LazyHTML.from_fragment()
    |> then(
      &(&1 |> LazyHTML.attribute("value") |> List.first() || String.trim(LazyHTML.text(&1)))
    )
  end

  # A saved form tells the page, the page its section, and the section the toasts: each is a message
  # the page sends itself, and a render is answered after those sent before it.
  defp settled(view), do: Enum.each(1..3, fn _hop -> render(view) end)

  defp elsewhere!(store, changes) do
    MishkaCommerce.update_store_profile!(
      MishkaCommerce.store_profile!(tenant: store.site.id, authorize?: false),
      Map.merge(%{legal_name: "Kiln", address: "1 St"}, changes),
      actor: Test.actor(store, @keeper)
    )
  end

  defp saved(store),
    do: MishkaCommerce.store_profile!(tenant: store.site.id, authorize?: false)

  test "a store's keeper changes its legal name in the window, and the card says so", %{
    site: site,
    store: store
  } do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)

    assert words(view, "commerce-settings-scope") =~ "Everything here is of localhost only."
    assert words(view, "commerce-settings-details-about") =~ "localhost"
    assert words(view, "commerce-settings-details-legal-name") == "Not set"
    assert words(view, "commerce-settings-details-currency") == "USD, US dollar"
    assert words(view, "commerce-settings-details-time-zone") == "Coordinated Universal Time"

    view
    |> opened()
    |> form()
    |> render_submit(%{
      "form" => %{"legal_name" => "Kiln and Co. Ltd", "address" => "14 Clay Street"}
    })

    settled(view)

    assert words(view, "commerce-settings-details-legal-name") == "Kiln and Co. Ltd"
    assert render(view) =~ "are saved."
    assert %{legal_name: "Kiln and Co. Ltd", version: 2} = saved(store)
  end

  test "each empty field is asked for in its own plain sentence", %{site: site} do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)

    refused =
      view
      |> opened()
      |> form()
      |> render_submit(%{"form" => %{"legal_name" => "", "address" => "1 Main St"}})

    assert refused =~ "Legal name is required"
    refute refused =~ "Address is required"
    refute refused =~ "legal_name,"
    refute refused =~ "Select..."
    settled(view)
    assert words(view, "commerce-settings-details-legal-name") == "Not set"
  end

  test "what was typed before a Discard is gone when the form opens again", %{
    site: site,
    store: store
  } do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)

    view |> opened() |> form() |> render_change(%{"form" => %{"phone" => "+49 30 1"}})
    assert typed(view, "phone") == "+49 30 1"

    render_click(view, "close_window", %{"id" => "commerce-settings-details"})
    assert render(view) =~ "Discard your changes?"
    view |> element("[data-role=gervaz-question] form") |> render_submit()

    opened(view)
    assert typed(view, "phone") == ""
    assert saved(store).phone == nil
  end

  test "the form opens on what is saved now, not on what the page loaded", %{
    site: site,
    store: store
  } do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)
    elsewhere!(store, %{phone: "+1 503 555"})
    settled(view)

    opened(view)
    assert typed(view, "phone") == "+1 503 555"
    assert typed(view, "legal_name") == "Kiln"
  end

  test "a save over somebody else's keeps what was typed, shows theirs and asks again", %{
    site: site,
    store: store
  } do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)
    opened(view)
    elsewhere!(store, %{legal_name: "Theirs Ltd", phone: "+1 503 555"})

    mine = %{"form" => %{"legal_name" => "Mine Ltd", "address" => "1 St", "phone" => ""}}
    refused = view |> form() |> render_submit(mine)

    assert refused =~ "Somebody else saved this while you had it open."
    assert refused =~ ~r/Somebody changed this to .+Theirs Ltd.+ meanwhile/u
    assert saved(store).legal_name == "Theirs Ltd"
    assert typed(view, "legal_name") == "Mine Ltd"
    assert typed(view, "phone") == "+1 503 555"

    view |> form() |> render_submit()
    settled(view)
    assert %{legal_name: "Mine Ltd", phone: "+1 503 555"} = saved(store)
  end

  test "a change made elsewhere shows without a reload", %{site: site, store: store} do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)
    elsewhere!(store, %{legal_name: "New Ltd"})
    settled(view)

    assert words(view, "commerce-settings-details-legal-name") == "New Ltd"
  end

  test "a master on All stores is asked which store, and then sees that one's", %{
    conn: conn,
    site: site
  } do
    {:ok, view, _html} = live(conn, @path)
    assert has_element?(view, "[data-testid=commerce-settings-store-pick]")
    refute has_element?(view, @card)

    send(view.pid, {:store_picked, site.id})
    assert_redirect(view, @path)

    {:ok, view, _html} = live(conn, @path)
    assert has_element?(view, @card)

    view
    |> opened()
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
