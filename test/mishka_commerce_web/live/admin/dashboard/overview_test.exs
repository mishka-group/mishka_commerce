# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.OverviewTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCmsCore.Runtime.States.SettingsState

  @path "/admin/dashboard/commerce"

  setup %{site: site} do
    on_exit(fn -> SettingsState.delete(site.id, "mishka_commerce.installed") end)
  end

  test "a master with no store yet picks the site and sets it up, then sees what to do first", %{
    conn: conn,
    site: site
  } do
    {:ok, view, _html} = live(conn, @path)
    refute has_element?(view, "[data-testid=commerce-overview]")

    render_submit(view, "extension_install", %{"site_id" => site.id})

    assert has_element?(view, "[data-testid=commerce-overview]")
    at_rest(view)
    assert words(view, "commerce-overview-needs") =~ "Nothing waits on you"
    assert MishkaCommerce.store_profile!(tenant: site.id, authorize?: false)
  end

  test "a site this page never offered is not set up", %{conn: conn} do
    {:ok, view, _html} = live(conn, @path)
    other = Ash.UUID.generate()
    render_submit(view, "extension_install", %{"site_id" => other})
    refute has_element?(view, "[data-testid=commerce-overview]")
  end

  @tag :store
  test "a master on All stores sees every store's day", %{conn: conn} do
    {:ok, view, _html} = live(conn, @path)
    assert words(view, "commerce-overview-scope") =~ "every store of this install"
    assert has_element?(view, "[data-testid=commerce-overview-settings]")
  end

  @tag :store
  test "an orders clerk sees their store's, with no way to its settings", %{site: site} do
    SettingsState.put(site.id, "mishka_commerce.installed", "0.0.1")
    {:ok, view, _html} = live(admin_conn(site, ["admin:dashboard:commerce:order"]), @path)

    assert words(view, "commerce-overview-scope") =~ "localhost and nothing else is on this page."
    refute has_element?(view, "[data-testid=commerce-overview-settings]")
  end

  @tag :store
  test "nobody without the shop's orders opens it", %{site: site} do
    for permissions <- [["admin:dashboard:blog:post"], ["admin:dashboard:commerce:settings"]],
        do: assert({:error, {:redirect, _elsewhere}} = live(admin_conn(site, permissions), @path))
  end
end
