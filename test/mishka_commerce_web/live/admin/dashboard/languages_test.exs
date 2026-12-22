# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.LanguagesTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCommerce.{Settings, Test}
  alias MishkaCommerce.Test.Hooks

  @moduletag :store
  @path "/admin/dashboard/commerce/languages"
  @keeper ["admin:dashboard:commerce:storefront"]

  setup %{site: site} do
    SettingsState.put(site.id, "site.languages", %{"value" => ["en", "ar"]})
    on_exit(fn -> SettingsState.delete(site.id, "site.languages") end)
  end

  defp opened(site, names \\ @keeper) do
    {:ok, view, _html} = live(admin_conn(site, names), @path)
    render_async(view, 5_000)
    settled(view)
    view
  end

  # What the page hears it reads again beside itself, so each read is waited for.
  defp settled(view) do
    Enum.each(1..2, fn _read ->
      Enum.each(1..4, fn _hop -> render(view) end)
      render_async(view, 5_000)
    end)
  end

  defp euro!(store, rate \\ "0.92") do
    MishkaCommerce.show_currency!(%{code: "EUR", rate: rate},
      tenant: store.site.id,
      actor: Test.actor(store, @keeper)
    )
  end

  defp row(view, event, params) do
    send(view.pid, {:row_action, event, params})
    settled(view)
  end

  defp set_rate(view, id) do
    view |> element("#commerce-languages-rate-of-#{id}") |> render_click()
    settled(view)
    render_async(view, 2_000)
  end

  defp input(html, name) do
    html
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[name='#{name}']")
    |> LazyHTML.attribute("value")
    |> List.first()
  end

  test "a language is taken out of the shop and put back, and the main one stays", %{
    site: site,
    store: store
  } do
    view = opened(site)
    assert words(view, "commerce-languages-stat-languages") =~ "2"
    assert words(view, "commerce-language-en") =~ "Main"
    assert words(view, "commerce-language-ar") =~ "Right to left"
    assert words(view, "commerce-language-ar-products") == "Products none yet"

    row(view, "language_switch", %{"id" => "ar", "on" => false})
    assert Settings.get("commerce.languages.hidden", store.site.id) == ["ar"]
    assert words(view, "commerce-language-ar") =~ "Not in the shop"
    assert words(view, "commerce-languages-stat-languages") =~ "1"

    refute has_element?(view, "[data-testid=commerce-language-en] [role=switch]")
    row(view, "language_switch", %{"id" => "en", "on" => false})
    assert Settings.get("commerce.languages.hidden", store.site.id) == ["ar"]

    row(view, "language_switch", %{"id" => "ar", "on" => true})
    assert Settings.get("commerce.languages.hidden", store.site.id) == []
  end

  test "a currency is added at a typed rate, with an example beside it", %{
    site: site,
    store: store
  } do
    view = opened(site)
    assert words(view, "commerce-languages-stat-base") =~ "USD"
    view |> element("[data-testid=commerce-languages-add]") |> render_click()
    render_async(view, 2_000)
    form = element(view, "#commerce-languages-add-currency form")

    typed = render_change(form, %{"form" => %{"code" => "EUR", "rate" => "0,92"}})
    assert unmarked(typed) =~ "22.99"

    render_submit(form, %{"form" => %{"code" => "EUR", "rate" => "0,92"}})
    settled(view)

    assert words(view, "commerce-currency-EUR") =~ "1 USD = 0.92 EUR"
    assert words(view, "commerce-languages-stat-shown") =~ "EUR"
    assert [%{code: "EUR", rate: rate}] = MishkaCommerce.shown_currencies!(tenant: site.id)
    assert Decimal.equal?(rate, "0.92")
    assert store.profile.currency == "USD"
  end

  test "a rate typed over somebody else's says so, and is not lost", %{site: site, store: store} do
    %{id: id} = euro = euro!(store)
    view = opened(site)
    set_rate(view, id)
    form = element(view, "#commerce-languages-rate form")
    assert form |> render() |> input("form[rate]") == "0.92"

    MishkaCommerce.set_currency_rate!(euro, %{rate: "0.95"},
      tenant: site.id,
      actor: Test.actor(store, @keeper)
    )

    assert render_submit(form, %{"form" => %{"rate" => "0.97"}}) =~
             "Somebody else saved this while you had it open."

    render_submit(form)
    settled(view)
    assert [%{rate: rate}] = MishkaCommerce.shown_currencies!(tenant: site.id)
    assert Decimal.equal?(rate, "0.97")
  end

  test "the browser opens the rate's window from its button, which takes the keyboard back", %{
    site: site,
    store: store
  } do
    %{id: id} = euro!(store)
    view = opened(site)
    assert view |> element("#commerce-languages-rate-of-#{id}") |> render() =~ "push_focus"

    set_rate(view, id)
    assert unmarked(render(view)) =~ "Set the rate"
    refute_push_event(view, "gervaz:exec-js", %{target: "commerce-languages-rate"}, 0)
  end

  test "a pressed switch is read again in its row, which stays the element it was", %{
    site: site,
    store: store
  } do
    %{id: id} = euro!(store)
    view = opened(site)

    for {switch, off} <- [
          {"#commerce-language_switch-ar", "Not in the shop"},
          {"#commerce-currency_switch-#{id}", nil}
        ] do
      view |> element(switch) |> render_click()
      settled(view)

      assert has_element?(
               view,
               "[phx-update=stream] > [id] > div[id] [role=cell][id] #{switch}[aria-checked=false]"
             )

      if off, do: assert(render(view) =~ off)
    end

    view |> element("#commerce-currency_switch-#{id}") |> render_click()
    settled(view)
    assert has_element?(view, "#commerce-currency_switch-#{id}[aria-checked=true]")
  end

  test "it says which currency is charged, with the way to change it for who may", %{
    site: site,
    store: store
  } do
    view = opened(site)
    refute has_element?(view, "[data-testid=commerce-languages-base-change]")
    assert Settings.get("commerce.languages.say_charged", store.site.id)

    view |> element("[phx-value-key='commerce.languages.say_charged']") |> render_click()
    refute Settings.get("commerce.languages.say_charged", store.site.id)

    owner = opened(site, @keeper ++ ["admin:dashboard:commerce:settings"])

    assert has_element?(
             owner,
             "a[data-testid=commerce-languages-base-change][href='/admin/dashboard/commerce/settings']"
           )
  end

  test "a currency is switched off, and removed after a question", %{site: site, store: store} do
    %{id: id} = euro!(store)
    view = opened(site)

    row(view, "currency_switch", %{"id" => id, "on" => false})
    assert words(view, "commerce-languages-stat-shown") =~ "no other currency"

    row(view, "currency_remove", %{"id" => id})
    assert unmarked(render(view)) =~ "Remove EUR?"
    assert [_still_there] = MishkaCommerce.shown_currencies!(tenant: site.id)
    view |> element("[data-role=gervaz-question] form") |> render_submit()
    settled(view)
    assert MishkaCommerce.shown_currencies!(tenant: site.id) == []
  end

  test "another store's currency is out of reach, by its id too", %{site: site} do
    other = Test.store()
    %{id: id} = euro!(other)
    view = opened(site)

    row(view, "currency_switch", %{"id" => id, "on" => false})
    render_hook(view, "currency_remove_now", %{"id" => id})
    assert [%{on: true}] = MishkaCommerce.shown_currencies!(tenant: other.site.id)
  end

  test "rounding is a switch of the store, and shows in its prices", %{site: site, store: store} do
    euro!(store)
    view = opened(site)
    assert words(view, "commerce-currency-EUR") =~ "22.99"
    assert words(view, "commerce-currency-EUR") =~ "comes to €22.08"
    assert words(view, "commerce-currency-EUR") =~ "set by hand"

    view |> element("[phx-value-key='commerce.languages.round_shown']") |> render_click()
    settled(view)
    assert words(view, "commerce-currency-EUR") =~ "22.08"
    refute words(view, "commerce-currency-EUR") =~ "rounded"
    refute has_element?(view, "[phx-value-key='commerce.languages.provider_rates']")
  end

  test "a plugin's rates and texts show while it is on", %{site: site, store: store} do
    euro!(store)
    view = opened(site)
    refute words(view, "commerce-languages-missing") =~ "Mug card"

    Test.plug_in(store, Hooks.Bank)
    Test.plug_in(store, Hooks.CardTexts)
    Test.switch!(store, "test.bank", true)
    settled(view)

    assert words(view, "commerce-currency-EUR") =~ "Test bank"
    assert has_element?(view, "[phx-value-key='commerce.languages.provider_rates']")
    assert words(view, "commerce-language-ar-test.card_texts") =~ "33%"
    assert words(view, "commerce-languages-stat-written") =~ "1 of 3"
    assert words(view, "commerce-languages-missing") =~ "Mug card"
    assert words(view, "commerce-language-ar-left") =~ "2 texts to translate"
    refute has_element?(view, "[data-testid=commerce-language-en-left]")

    view |> element("[data-testid=commerce-languages-missing-language-en]") |> render_click()
    settled(view)
    refute words(view, "commerce-languages-missing") =~ "Mug card"

    view |> element("[data-testid=commerce-language-ar-left]") |> render_click()
    settled(view)
    assert words(view, "commerce-languages-missing") =~ "Mug card"
  end

  test "the tile of what is written follows the texts, though nothing else changed", %{
    site: site,
    store: store
  } do
    view = opened(site)
    refute has_element?(view, "[data-testid=commerce-languages-stat-written]")
    Test.plug_in(store, Hooks.CardTexts)
    settled(view)
    assert words(view, "commerce-languages-stat-written") =~ "1 of 3"
  end

  test "a master on All stores picks one first, and a packer never opens it", %{
    conn: conn,
    site: site
  } do
    {:ok, view, _html} = live(conn, @path)
    assert has_element?(view, "[data-testid=commerce-languages-store-pick]")
    refute has_element?(view, "[data-testid=commerce-languages-money]")

    send(view.pid, {:store_picked, site.id})
    assert_redirect(view, @path)
    {:ok, view, _html} = live(conn, @path)
    assert has_element?(view, "[data-testid=commerce-languages-money]")

    assert {:error, {:redirect, _elsewhere}} =
             live(admin_conn(site, ["admin:dashboard:commerce:order"]), @path)
  end
end

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.LanguagesNoStoreTest do
  use MishkaCommerce.ConnCase, async: false

  test "a site that is no store is told how to become one", %{site: site} do
    {:ok, view, _html} =
      live(
        admin_conn(site, ["admin:dashboard:commerce:*"]),
        "/admin/dashboard/commerce/languages"
      )

    assert words(view, "commerce-languages-no-store") =~ "not a store yet"
  end
end
