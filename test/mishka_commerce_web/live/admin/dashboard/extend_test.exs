# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.ExtendTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCommerce.{Events, PluginRun, Plugins, Test, TestLoyalty}
  alias MishkaCommerce.Extend.Runs

  @moduletag :store
  @path "/admin/dashboard/commerce/extend"
  @keeper ["admin:dashboard:commerce:extend"]
  @key TestLoyalty.key()

  setup %{store: store} do
    Enum.each(TestLoyalty.modules(), &Test.plug_in(store, &1))
  end

  defp opened(site, path \\ @path, names \\ @keeper) do
    {:ok, view, _html} = live(admin_conn(site, names), path)
    at_rest(view)
    view
  end

  defp turn(view, site, on?) do
    send(
      view.pid,
      {:row_action, "plugin_switch", %{"id" => @key, "site_id" => site.id, "on" => on?}}
    )

    at_rest(view)
  end

  test "who may not is not let in, and a buyer's packer sees no entry", %{site: site} do
    for path <- [@path, "#{@path}/#{@key}"] do
      assert {:error, {kind, _to}} =
               live(admin_conn(site, ["admin:dashboard:commerce:order"]), path)

      assert kind in [:redirect, :live_redirect]
    end
  end

  test "the list says each plugin in its words and mark, and its switch turns it here alone", %{
    site: site
  } do
    view = opened(site)
    list = words(view, "commerce-extend-installed")
    assert list =~ "Loyalty points"
    assert list =~ "Gives a buyer points for each order."
    assert list =~ "Test Shop"
    assert render(view) =~ "#fdf3dc"
    refute list =~ "MishkaCommerce.TestLoyalty"

    turn(view, site, false)
    refute Plugins.on?(TestLoyalty.Step, site.id)
    assert unmarked(render(view)) =~ "Loyalty points is off"

    send(view.pid, {:toast_undo, {:plugin, @key, site.id, true}})
    at_rest(view)
    assert Plugins.on?(TestLoyalty.Step, site.id)
  end

  test "a plugin that holds it on says why", %{site: site, store: store} do
    no = "Ten orders wait for their points."
    Test.answer(store, Events.extend_before_switch_off(), fn _payload -> {:refuse, no} end)
    view = opened(site)
    turn(view, site, false)
    assert unmarked(render(view)) =~ no
    assert Plugins.on?(TestLoyalty.Step, site.id)
  end

  test "one that fails is told of, and the page stands", %{site: site} do
    for _run <- 1..2,
        do: PluginRun.ask(Events.order_before_place(), %{order: :broken}, site.id)

    Runs.flush(site.id)
    view = opened(site)
    assert words(view, "commerce-extend-stat-failed") =~ "2"
    assert words(view, "commerce-extend-health") =~ "Loyalty points"

    view
    |> element("[data-testid=commerce-extend-only] [phx-value-option=failing]")
    |> render_click()

    at_rest(view)
    assert words(view, "commerce-extend-installed") =~ "Loyalty points"

    page = opened(site, "#{@path}/#{@key}")
    failure = words(page, "commerce-module-failure")
    assert failure =~ "ArgumentError"
    refute render(page) =~ "pat@example.com"
  end

  test "the map finds a place by its words", %{site: site} do
    view = opened(site)
    assert words(view, "commerce-extend-points") =~ "Loyalty points"

    view
    |> element("#commerce-extend-slots-search")
    |> render_change(%{"text" => "nothing is called so"})

    assert words(view, "commerce-extend-slots-none") != ""
  end

  describe "one plugin" do
    test "says what it adds, has the card of a plugin, and turns", %{site: site} do
      view = opened(site, "#{@path}/#{@key}")
      assert words(view, "commerce-module-adds") =~ "Points given"
      assert words(view, "commerce-module-places") =~ "A filter on Orders"
      assert words(view, "commerce-module-moments") =~ "Before an order is placed"
      assert render(view) =~ "loyalty-card"

      view |> element("[data-testid=commerce-module-switch]") |> render_click()
      at_rest(view)
      refute Plugins.on?(TestLoyalty.Step, site.id)
      refute render(view) =~ "loyalty-card"
    end

    test "its settings are a form of its struct, and a secret never comes back", %{site: site} do
      view = opened(site, "#{@path}/#{@key}")
      form = element(view, "[data-testid=commerce-module-settings] form")
      assert render(form) =~ "Save"
      refute render(form) =~ "Create"
      assert render(form) =~ "Points for each unit"

      render_submit(form, %{
        "form" => %{
          "values" => %{
            "rate" => "12",
            "welcome" => "false",
            "password_fields" => %{"api_token" => "tell-nobody"}
          }
        }
      })

      at_rest(view)
      assert unmarked(render(view)) =~ "The settings are saved."

      assert %{rate: 12, welcome: false, api_token: "tell-nobody"} =
               Plugins.settings(@key, site.id)

      refute render(view) =~ "tell-nobody"

      refute inspect(:sys.get_state(view.pid), limit: :infinity, printable_limit: :infinity) =~
               "tell-nobody"

      again = opened(site, "#{@path}/#{@key}")
      assert has_element?(again, "[data-testid=commerce-module-settings] input[value=\"12\"]")
      refute render(again) =~ "tell-nobody"

      again
      |> element("[data-testid=commerce-module-settings] form")
      |> render_submit(%{"form" => %{"values" => %{"rate" => "99"}}})

      at_rest(again)
      assert %{rate: 12, api_token: "tell-nobody"} = Plugins.settings(@key, site.id)
    end

    test "one that is not there says so", %{site: site} do
      view = opened(site, "#{@path}/test_shop.none")
      assert words(view, "commerce-module-not-here") != ""
    end
  end

  test "a master of all stores turns it for each, and everywhere at once", %{
    conn: conn,
    site: site
  } do
    other = Test.store()
    for plugin <- TestLoyalty.modules(), do: Test.plug_in(other, plugin)
    {:ok, view, _html} = live(conn, "#{@path}/#{@key}")
    at_rest(view)
    assert words(view, "commerce-module-stores") != ""

    view |> element("[data-testid=commerce-module-everywhere-off]") |> render_click()
    assert Plugins.on?(TestLoyalty.Step, site.id)
    view |> element("[data-role=gervaz-question] form") |> render_submit()
    at_rest(view)
    refute Plugins.on?(TestLoyalty.Step, site.id)
    refute Plugins.on?(TestLoyalty.Step, other.site.id)
  end
end
