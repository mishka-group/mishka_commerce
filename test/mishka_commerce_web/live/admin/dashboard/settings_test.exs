# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.SettingsTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCommerce.{Settings, Test}

  @moduletag :store
  @path "/admin/dashboard/commerce/settings"
  @keeper ["admin:dashboard:commerce:settings"]

  @card "[data-testid=commerce-settings-details-card]"

  # Opens the form as the button does. A gervaz form reads its record in a task, and is drawn when that
  # is done.
  defp opened(view) do
    view |> element("[data-testid=commerce-settings-details-change]") |> render_click()
    at_rest(view)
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
      "form" => %{
        "legal_name" => "Kiln and Co. Ltd",
        "address" => "14 Clay Street",
        "home_country" => "US"
      }
    })

    at_rest(view)

    assert words(view, "commerce-settings-details-legal-name") == "Kiln and Co. Ltd"
    assert render(view) =~ "are saved."
    assert %{legal_name: "Kiln and Co. Ltd", home_country: "US", version: 2} = saved(store)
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
    at_rest(view)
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
    at_rest(view)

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
    at_rest(view)
    assert %{legal_name: "Mine Ltd", phone: "+1 503 555"} = saved(store)
  end

  test "a change made elsewhere shows without a reload", %{site: site, store: store} do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)
    elsewhere!(store, %{legal_name: "New Ltd"})
    at_rest(view)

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

    at_rest(view)

    assert words(view, "commerce-settings-details-legal-name") == "By the master"
  end

  test "the cards of the page say what is true of the store", %{site: site, store: store} do
    Test.actor(store, :packer)
    {:ok, view, _html} = live(admin_conn(site, ["admin:dashboard:commerce:*"]), @path)

    assert words(view, "commerce-settings-numbers-next") == store.profile.order_prefix <> "-1001"
    assert words(view, "commerce-settings-plan") =~ "Your own server"
    assert words(view, "commerce-settings-role-packer") =~ "Packer"
    assert words(view, "commerce-settings-role-packer") =~ "1"
    assert words(view, "commerce-settings-tile-languages") =~ "USD"
    assert words(view, "commerce-settings-pause") =~ "The store is not open yet"
    assert words(view, "commerce-settings-rules-card") =~ "Cancel an unpaid order after"
    refute has_element?(view, "[data-testid=commerce-settings-roles-users]")
    refute has_element?(view, "[data-testid=commerce-settings-changes-activity]")
  end

  test "a set of permissions opens beside the page, with what it may do", %{site: site} do
    {:ok, view, _html} = live(admin_conn(site, ["admin:dashboard:commerce:*"]), @path)
    refute has_element?(view, "[data-testid=commerce-settings-role-can]")

    view |> element("[data-testid=commerce-settings-role-packer]") |> render_click()
    assert words(view, "commerce-settings-role-can") =~ "Packing, labels"
    refute words(view, "commerce-settings-role-can") =~ "Give money back"

    view |> element("[data-testid=commerce-settings-role-owner]") |> render_click()
    assert words(view, "commerce-settings-role-can") =~ "All of Commerce"
    view |> element("#commerce-settings-store-roles-drawer-close") |> render_click()
    refute has_element?(view, "[data-testid=commerce-settings-role-can]")
  end

  test "a tile leads only who may open its page", %{site: site} do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)
    refute has_element?(view, "[data-testid=commerce-settings-setup]")
  end

  test "the store opens, is paused after a question and opens again", %{site: site, store: store} do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)
    press(view, "commerce-settings-pause-button")
    assert unmarked(render(view)) =~ "The store needs its legal name first."
    assert saved(store).state == :setting_up

    elsewhere!(store, %{})
    press(view, "commerce-settings-pause-button")
    assert saved(store).state == :open

    press(view, "commerce-settings-pause-button")
    assert unmarked(render(view)) =~ "Pause localhost?"
    assert saved(store).state == :open
    view |> element("[data-role=gervaz-question] form") |> render_submit()
    at_rest(view)

    assert saved(store).state == :paused
    assert words(view, "commerce-settings-paused") =~ "localhost is paused: nobody can buy"
    press(view, "commerce-settings-open-again")
    assert saved(store).state == :open
    refute has_element?(view, "[data-testid=commerce-settings-paused]")
  end

  test "the next order's prefix is changed in its window", %{site: site, store: store} do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)
    press(view, "commerce-settings-numbers-change")
    at_rest(view)
    form = element(view, "#commerce-settings-numbers form")

    assert render_submit(form, %{"form" => %{"order_prefix" => "K!"}}) =~
             "Use two to four letters or digits"

    render_submit(form, %{"form" => %{"order_prefix" => "zz"}})
    at_rest(view)

    assert words(view, "commerce-settings-numbers-next") == "ZZ-1001"
    assert saved(store).order_prefix == "ZZ"
  end

  test "the currency is changed while there is no amount in it", %{site: site, store: store} do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)
    assert words(view, "commerce-settings-currency-rule") =~ "until the store has its first price"

    press(view, "commerce-settings-currency-change")
    at_rest(view)

    view
    |> element("#commerce-settings-currency form")
    |> render_submit(%{"form" => %{"currency" => "EUR"}})

    at_rest(view)
    assert words(view, "commerce-settings-details-currency") == "EUR, euro"
    assert saved(store).currency == "EUR"
  end

  test "a plugin's section comes and goes with its switch", %{site: site, store: store} do
    {:ok, view, _html} = live(admin_conn(site, @keeper), @path)
    refute has_element?(view, "[data-testid=gift-section]")

    Test.plug_in(store, MishkaCommerce.Test.Hooks.GiftSection)
    Test.switch!(store, "test.gift_section", true)
    at_rest(view)
    assert words(view, "gift-section") == "Gifts of localhost"

    Test.switch!(store, "test.gift_section", false)
    at_rest(view)
    refute has_element?(view, "[data-testid=gift-section]")
  end

  describe "the rules" do
    setup do
      MishkaCommerce.DataCase.rules!()
    end

    test "a switch is saved as it is pressed, and a number in its window", %{
      site: site,
      store: store
    } do
      {:ok, view, _html} = live(admin_conn(site, @keeper), @path)
      at_rest(view)
      assert words(view, "commerce-settings-rules-card") =~ "Order without an account"
      refute words(view, "commerce-settings-rules-card") =~ "Hide what is sold out"

      view
      |> element(
        "[data-testid=commerce-settings-rules-card] [aria-label='Order without an account']"
      )
      |> render_click()

      at_rest(view)
      refute Settings.get("commerce.test.guests", store.site.id)

      view
      |> element("[data-opens=commerce-settings-rule][phx-click*='commerce.test.unpaid_days']")
      |> render_click()

      at_rest(view)
      form = element(view, "#commerce-settings-rule form")

      assert unmarked(render_submit(form, %{"form" => %{"value" => "15"}})) =~
               "A whole number from 1 to 14."

      render_submit(form, %{"form" => %{"value" => "5"}})
      at_rest(view)
      assert Settings.get("commerce.test.unpaid_days", store.site.id) == 5

      view |> element("[data-testid=commerce-settings-rules-group-stock]") |> render_click()
      at_rest(view)
      assert words(view, "commerce-settings-rules-card") =~ "Hide what is sold out"
    end

    test "a key that is no rule is not written, whatever is sent", %{site: site, store: store} do
      {:ok, view, _html} = live(admin_conn(site, @keeper), @path)
      key = "commerce.languages.round_shown"
      send(view.pid, {:row_action, "rule_switch", %{"id" => key, "on" => false}})
      at_rest(view)
      assert Settings.get(key, store.site.id)
    end
  end

  defp press(view, testid) do
    view |> element("[data-testid=#{testid}]") |> render_click()
    at_rest(view)
  end

  test "who may not change the settings does not open them", %{site: site} do
    assert {:error, {:redirect, _elsewhere}} =
             live(admin_conn(site, ["admin:dashboard:commerce:order"]), @path)
  end
end
