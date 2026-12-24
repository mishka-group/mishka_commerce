# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.StorefrontTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  require Ash.Query

  alias MishkaCmsCore.Runtime.{Component, Page}
  alias MishkaCmsCore.Runtime.Handlers.UiKitUpgrade
  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCommerce.{Plugins, Settings, Test}
  alias MishkaCommerce.Storefront.{Feeds, Kit, Pages, Policies}
  alias MishkaCommerce.Test.World

  @moduletag store: :shop
  @path "/admin/dashboard/commerce/storefront"
  @keeper ["admin:dashboard:commerce:storefront"]

  setup %{store: store, site: site} do
    %{
      world: %{World.world() | here: :shop, stores: %{shop: store}},
      keeper: admin_conn(site, @keeper)
    }
  end

  defp open(conn) do
    {:ok, view, _html} = live(conn, @path)
    at_rest(view)
    view
  end

  defp row(view, event, params) do
    send(view.pid, {:row_action, event, params})
    at_rest(view)
  end

  defp press(view, selector) do
    view |> element(selector) |> render_click()
    at_rest(view)
  end

  defp toast(view) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("[data-role=gervaz-toast]")
    |> Enum.map_join(" ", &LazyHTML.text/1)
    |> unmarked()
  end

  defp undo(view) do
    [id] =
      ~r/id="(?<id>gervaz-toasts-\d+)" data-role="gervaz-toast"/
      |> Regex.scan(render(view), capture: :all_names)
      |> List.last()

    view |> element("##{id} button", "Undo") |> render_click()
    at_rest(view)
  end

  defp lives_at(site, address) do
    MishkaCommerce.Repo.query!(
      "UPDATE mishka_commerce_store_profiles SET legal_name = 'Kiln Clay BV', address = $1 WHERE site_id = $2",
      [address, Ecto.UUID.dump!(site.id)]
    )
  end

  defp shown?(site, record), do: Enum.find(Pages.all(site.id), &(&1.record == record)).page.active

  defp block(site, name) do
    Component
    |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
    |> Ash.Query.filter(site_id == ^site.id and name == ^name)
    |> Ash.read_one!()
  end

  defp left_by_an_older_version(site, name, template, digest) do
    edit =
      &(&1 |> Ash.Changeset.for_update(:master_update, &2, authorize?: false) |> Ash.update!())

    row = site |> block(name) |> edit.(%{template: template})
    edit.(row, %{extra: Map.put(row.extra, "ui_kit_digest", digest.(row))})
  end

  test "only who keeps the storefront opens it", %{site: site} do
    assert {:error, {:redirect, _elsewhere}} =
             live(admin_conn(site, ["admin:dashboard:commerce:order"]), @path)
  end

  test "it lists the pages with their addresses, and stops and shows one, with an undo", %{
    keeper: keeper,
    site: site
  } do
    view = open(keeper)
    assert words(view, "commerce-storefront-scope") =~ "10 pages made by Commerce"
    assert words(view, "commerce-storefront-pages") =~ "/shop/{product}"
    assert words(view, "commerce-storefront-pages") =~ "Product list"

    row(view, "page_show", %{"id" => "commerce:shop", "on" => false})
    refute shown?(site, "commerce:shop")
    assert toast(view) =~ "is not shown to visitors any more"
    assert words(view, "commerce-storefront-stat-pages") =~ "9 of 10"

    undo(view)
    assert shown?(site, "commerce:shop")

    row(view, "page_show", %{"id" => "commerce:stop_link", "on" => false})
    assert shown?(site, "commerce:stop_link")
    assert render(view) =~ "are not sent until it is back"
  end

  test "an update writes the blocks nobody edited, and an edited one only when asked", %{
    keeper: keeper,
    site: site
  } do
    {:ok, _installed} = Kit.install!(site.id)
    shipped = block(site, "commerce-search-box").template
    left_by_an_older_version(site, "commerce-filters", "<p>Older</p>", &UiKitUpgrade.digest/1)

    left_by_an_older_version(site, "commerce-search-box", "<p>Mine</p>", fn _row ->
      "what was installed"
    end)

    view = open(admin_conn(site, ["*"]))
    view |> element("#commerce-kit-upgrade-form") |> render_submit()
    assert has_element?(view, "#commerce-kit-upgrade-ready", "commerce-filters")
    assert has_element?(view, "#commerce-kit-upgrade-choice", "commerce-search-box")

    press(view, "#commerce-kit-upgrade-safe")
    refute block(site, "commerce-filters").template == "<p>Older</p>"
    assert block(site, "commerce-search-box").template == "<p>Mine</p>"

    press(view, "#commerce-kit-upgrade-all")
    assert block(site, "commerce-search-box").template == shipped

    refute has_element?(open(keeper), "#commerce-kit-upgrade-open")
  end

  defp gone(site, record) do
    %{page: page} = Enum.find(Pages.all(site.id), &(&1.record == record))

    Page
    |> Ash.get!(page.id, action: :master_get, authorize?: false)
    |> Ash.destroy!(action: :master_destroy, authorize?: false)
  end

  test "repair says what it did, also when nothing was missing", %{site: site} do
    {:ok, _installed} = Kit.install!(site.id)
    view = open(admin_conn(site, ["*"]))
    repair = fn -> view |> element("#commerce-provision-form") |> render_submit() end

    repair.()
    at_rest(view)
    assert toast(view) =~ "This site already has everything the shop ships. Nothing to add."

    gone(site, "commerce:shop")
    repair.()
    at_rest(view)
    assert toast(view) =~ "Somebody deleted these pages, so they stay away: Shop."

    view |> element("button", "Add the shop pages") |> render_click()
    at_rest(view)
    assert shown?(site, "commerce:shop")
  end

  test "a shop with no pages says that buyers cannot see it, and one press adds them", %{
    keeper: keeper,
    site: site
  } do
    refute has_element?(open(keeper), "[data-testid=commerce-storefront-gone]")
    for %{record: record} <- Pages.all(site.id), do: gone(site, record)

    view = open(keeper)
    assert words(view, "commerce-storefront-gone") =~ "Buyers cannot see the shop"
    refute words(view, "commerce-storefront-pages") =~ "Make it again"

    view |> element("button", "Add the shop pages") |> render_click()
    at_rest(view)
    for %{record: record} <- Pages.all(site.id), do: assert(shown?(site, record))
    refute has_element?(view, "[data-testid=commerce-storefront-gone]")
    assert toast(view) =~ "Buyers can see the shop"
  end

  test "a page of the shop that was deleted is made again", %{keeper: keeper, site: site} do
    %{page: page} = Enum.find(Pages.all(site.id), &(&1.record == "commerce:shop"))

    Page
    |> Ash.get!(page.id, action: :master_get, authorize?: false)
    |> Ash.destroy!(action: :master_destroy, authorize?: false)

    view = open(keeper)
    assert words(view, "commerce-storefront-pages") =~ "Missing"
    row(view, "page_again", %{"id" => "commerce:shop"})
    assert shown?(site, "commerce:shop")
  end

  test "a page a store is older than comes with the blocks it stands on", %{
    keeper: keeper,
    site: site
  } do
    %{page: page} = Enum.find(Pages.all(site.id), &(&1.record == "commerce:pay_link"))

    Page
    |> Ash.get!(page.id, action: :master_get, authorize?: false)
    |> Ash.destroy!(action: :master_destroy, authorize?: false)

    MishkaCommerce.Repo.query!(
      "DELETE FROM components WHERE site_id = $1 AND name = 'commerce-order-pay'",
      [Ecto.UUID.dump!(site.id)]
    )

    view = open(keeper)
    row(view, "page_again", %{"id" => "commerce:pay_link"})
    assert shown?(site, "commerce:pay_link")
    assert %{template: "" <> _drawn} = block(site, "commerce-order-pay")
  end

  test "a page of rules goes from missing to a draft to live, and the checkout says what it lacks",
       %{
         keeper: keeper,
         site: site
       } do
    view = open(keeper)
    assert words(view, "commerce-storefront-not-linked") =~ "Privacy (missing)"

    row(view, "policy_start", %{"id" => "privacy"})
    assert {:draft, page} = Policies.state(site.id, "privacy")
    assert page.path =~ "/policies/privacy"
    assert words(view, "commerce-storefront-not-linked") =~ "Privacy (a draft)"

    row(view, "policy_publish", %{"id" => "privacy"})
    assert {:draft, _page} = Policies.state(site.id, "privacy")
    render_click(view, "policy_publish_now", %{"id" => "privacy"})
    at_rest(view)
    assert {:live, _page} = Policies.state(site.id, "privacy")
    refute words(view, "commerce-storefront-not-linked") =~ "Privacy"
  end

  test "an open shop is told which rules a buyer cannot read, and publishes our text once it is read",
       %{
         keeper: keeper,
         site: site
       } do
    missing = "commerce-storefront-rules-missing"
    view = open(keeper)

    for name <- ["Refunds and returns", "Privacy", "Terms of sale", "Delivery"],
        do: assert(words(view, missing) =~ name)

    press(view, "[data-testid=commerce-storefront-rule-refunds] button")
    assert words(view, "commerce-storefront-policy-text") =~ "You have 14 days"
    assert {:missing, nil} = Policies.state(site.id, "refunds")

    press(view, "[data-testid=commerce-storefront-policy-publish]")
    assert {:live, _page} = Policies.state(site.id, "refunds")
    refute words(view, missing) =~ "Refunds"

    press(view, "[data-testid=commerce-storefront-rule-privacy] button")
    press(view, "[data-testid=commerce-storefront-policy-draft]")
    assert {:draft, _page} = Policies.state(site.id, "privacy")
    assert words(view, missing) =~ "A draft"

    press(
      view,
      "[data-testid=commerce-storefront-rule-privacy] button[phx-click=policy_publish_draft]"
    )

    render_click(view, "policy_publish_now", %{"id" => "privacy"})
    at_rest(view)
    refute words(view, missing) =~ "Privacy"

    press(view, "[data-testid=commerce-storefront-rule-terms] button")
    assert words(view, "commerce-storefront-policy-text") =~ "Ask somebody who may open them"
    refute has_element?(view, "[data-testid=commerce-storefront-policy-publish]")
    render_click(view, "policy_publish_text", %{})
    assert {:missing, nil} = Policies.state(site.id, "terms")

    view = open(admin_conn(site, @keeper ++ ["admin:dashboard:commerce:settings"]))
    lives_at(site, nil)
    press(view, "[data-testid=commerce-storefront-rule-terms] button")
    assert words(view, "commerce-storefront-policy-lacks") =~ "who sells"
    render_click(view, "policy_publish_text", %{})
    assert {:missing, nil} = Policies.state(site.id, "terms")

    lives_at(site, "Oude Kade 4, Delft")
    press(view, "[data-testid=commerce-storefront-rule-terms] button")
    assert words(view, "commerce-storefront-policy-text") =~ "Oude Kade 4, Delft"
    press(view, "[data-testid=commerce-storefront-policy-publish]")
    assert {:live, %{template: _template}} = Policies.state(site.id, "terms")
  end

  test "a seller whose shop is in another language is told that our text is in English, and where it is translated",
       %{keeper: keeper, site: site} do
    note = "commerce-storefront-policy-english"
    view = open(keeper)
    press(view, "[data-testid=commerce-storefront-rule-refunds] button")
    refute has_element?(view, "[data-testid=#{note}]")

    SettingsState.put(site.id, "site.languages", %{"value" => ["ar", "en"]})
    on_exit(fn -> SettingsState.delete(site.id, "site.languages") end)
    view = open(keeper)
    press(view, "[data-testid=commerce-storefront-rule-refunds] button")
    assert words(view, note) =~ "English"
    assert words(view, note) =~ "Arabic"
    assert has_element?(view, "[data-testid=commerce-storefront-policy-text][lang=en][dir=ltr]")
  end

  test "the switches of the checkout and the search engines are kept, with an undo", %{
    keeper: keeper,
    site: site
  } do
    view = open(keeper)

    for {key, default} <- [
          {"commerce.checkout.guest", true},
          {"commerce.checkout.terms", false},
          {"commerce.storefront.sitemap", true}
        ] do
      assert Settings.get(key, site.id) == default
      render_click(view, "setting", %{"key" => key})
      at_rest(view)
      assert Settings.get(key, site.id) == not default
      undo(view)
      assert Settings.get(key, site.id) == default
    end
  end

  test "the search form refuses a wrong line, saves a right one and takes it back", %{
    keeper: keeper,
    site: site
  } do
    view = open(keeper)
    press(view, "[data-testid=commerce-storefront-search-change]")
    form = element(view, "#commerce-storefront-search form")

    wrong = %{"form" => %{"looks" => ["name"], "filters" => ["price"], "same" => "mug"}}
    render_submit(form, wrong)
    assert form |> render() |> unmarked() =~ "Line 1 needs two words"
    assert Settings.get("commerce.storefront.same_words", site.id) == ""

    none = %{"form" => %{"looks" => [""], "filters" => [""], "same" => ""}}
    render_submit(form, none)
    assert form |> render() |> unmarked() =~ "Pick at least one place to look."

    right = %{
      "form" => %{"looks" => ["name", "sku"], "filters" => ["price"], "same" => "mug = cup"}
    }

    render_submit(form, right)
    at_rest(view)
    assert Settings.get("commerce.storefront.search_in", site.id) == ["name", "sku"]
    assert words(view, "commerce-storefront-search") =~ "mug = cup"
    assert toast(view) =~ "looks at 2 places, a list has 1 filter, and 1 group of words"

    undo(view)
    assert Settings.get("commerce.storefront.same_words", site.id) == ""
    assert Settings.get("commerce.storefront.search_in", site.id) == ["name", "text", "tags"]
  end

  test "a feed is switched off and on, and asked for again", %{keeper: keeper, site: site} do
    view = open(keeper)
    render_click(view, "feed_switch", %{"key" => "plain"})
    at_rest(view)
    refute Feeds.on?(site.id, "plain")
    assert toast(view) =~ "is off"
    render_click(view, "feed_build", %{"key" => "plain"})
    assert toast(view) =~ "Switch it on first"

    render_click(view, "feed_switch", %{"key" => "plain"})
    render_click(view, "feed_build", %{"key" => "plain"})
    at_rest(view)
    assert [{_plugin, %{asked_at: %DateTime{}}}] = Feeds.all(site.id)
  end

  test "what a plugin brings shows while it is on, and is gone when it is off", %{
    keeper: keeper,
    store: store
  } do
    plugins = [MyShop.SizeGuide, MyShop.PriceList, MyShop.CookiePolicy, MyShop.Analytics]
    for plugin <- plugins, do: Test.plug_in(store, plugin)
    view = open(keeper)

    parts = %{
      "commerce-storefront-blocks" => "Size guide",
      "commerce-storefront-feeds" => "Price list",
      "commerce-storefront-policies" => "Cookies",
      "commerce-storefront-tags" => "Analytics tag"
    }

    for {card, name} <- parts, do: assert(words(view, card) =~ name)

    row(view, "block_open", %{"id" => "my-shop-size-guide"})
    press(view, "[data-testid=commerce-storefront-block-put]")
    refute words(view, "commerce-storefront-blocks") =~ "Not in the page builder yet"

    for plugin <- plugins, do: Test.switch!(store, Plugins.plugin_key(plugin), false)
    at_rest(view)
    for {card, name} <- parts, do: refute(words(view, card) =~ name)
  end

  test "the look of a card and the shape of a photo are drawn on live products", %{
    keeper: keeper,
    world: world,
    site: site
  } do
    MishkaCommerce.Test.Catalogue.live(world, :mug)
    view = open(keeper)
    assert has_element?(view, "[data-testid=commerce-look-card]")
    render_click(view, "card", %{"option" => "framed"})
    render_click(view, "photo", %{"option" => "wide"})
    render_click(view, "photo", %{"option" => "round"})
    assert Settings.get("commerce.storefront.card", site.id) == "framed"
    assert Settings.get("commerce.storefront.photo", site.id) == "wide"
  end

  test "each language has its addresses, and the file has a line for each", %{
    keeper: keeper,
    site: site
  } do
    SettingsState.put(site.id, "site.languages", %{"value" => ["en", "fa"]})
    on_exit(fn -> SettingsState.delete(site.id, "site.languages") end)

    view = open(keeper)
    render_click(view, "language", %{"option" => "fa"})
    at_rest(view)
    assert words(view, "commerce-storefront-pages") =~ "/fa/shop"

    file =
      keeper |> get(@path <> "/export?site=#{site.id}&columns=address,state") |> response(200)

    assert file =~ "/fa/shop/{product},Shown"
    assert length(String.split(file, "\r\n", trim: true)) == 21
  end

  test "the file is for who keeps the storefront of that store", %{site: site} do
    for conn <- [admin_conn(site, ["admin:dashboard:commerce:order"])],
        do: assert_error_sent(404, fn -> get(conn, @path <> "/export?site=#{site.id}") end)

    other = Test.store()

    assert_error_sent(404, fn ->
      get(admin_conn(site, @keeper), @path <> "/export?site=#{other.site.id}")
    end)
  end
end
