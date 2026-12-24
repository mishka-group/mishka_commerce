# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.CustomersTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Test.Text
  alias MishkaCommerce.{Amount, Buyers, Test}

  @moduletag :store
  @path "/admin/dashboard/commerce/customers"
  @keeper ["admin:dashboard:commerce:customer"]

  defp by(store), do: [tenant: store.site.id, actor: Test.actor(store, @keeper)]

  defp customer(store, name, facts \\ %{}) do
    email = String.downcase(String.replace(name, " ", ".")) <> "@example.com"
    MishkaCommerce.create_customer!(Map.merge(%{name: name, email: email}, facts), by(store))
  end

  defp list(conn) do
    {:ok, view, _html} = live(conn, @path)
    at_rest(view)
    view
  end

  defp filter(view, values) do
    view |> element("#commerce-customers form[phx-change=filter]") |> render_change(values)
    at_rest(view)
  end

  defp pick(view, customers) do
    for %{id: id} <- customers do
      view |> element("[phx-click=toggle_select][phx-value-id='#{id}']") |> render_click()
    end

    view
  end

  defp submit(view, window, values) do
    at_rest(view)
    view |> element("##{window} form") |> render_submit(%{"form" => values})
    at_rest(view)
  end

  # A button of a toast or of the list tells the page, and the page the list: each is a message.

  defp names(store) do
    MishkaCommerce.list_customers!(by(store)) |> Enum.map(& &1.name) |> Enum.sort()
  end

  test "a store's keeper sees its own customers and nobody else's, without a store column", %{
    site: site,
    store: store
  } do
    customer(store, "Mara Voss", %{city: "Portland", country: "US", tag: "Cafe", agreed: true})
    customer(Test.store(), "Someone Else")

    view = list(admin_conn(site, @keeper))
    html = render(view)

    assert html =~ "Mara Voss"
    assert html =~ "mara.voss@example.com"
    assert Text.unmarked(html) =~ "Portland, United States"
    assert html =~ "Cafe"
    refute html =~ "Someone Else"
    refute has_element?(view, "[data-role=column-title]", "Store")
    assert words(view, "commerce-customers-segments") == "Segments"
    assert words(view, "commerce-customers-tile-all") =~ "1"
    assert words(view, "commerce-customers-tile-mail") =~ "100%"
  end

  test "a master on All stores sees every store's, with a store column", %{
    conn: conn,
    store: store
  } do
    other = Test.store()
    customer(store, "Mara Voss")
    customer(other, "Someone Else")
    html = conn |> list() |> render()

    assert html =~ "Mara Voss"
    assert html =~ "Someone Else"
    assert html =~ other.site.name
  end

  test "a master who picked one store sees that store's alone, and works in it", %{
    conn: conn,
    store: store
  } do
    mara = customer(store, "Mara Voss")
    foreign = customer(Test.store(), "Someone Else")

    {:ok, picker, _html} = live(conn, "/admin/dashboard/commerce/languages")
    send(picker.pid, {:store_picked, store.site.id})
    assert_redirect(picker, "/admin/dashboard/commerce/languages")

    html = conn |> list() |> render()
    assert html =~ "Mara Voss"
    refute html =~ "Someone Else"

    {:ok, _view, html} = live(conn, "#{@path}/#{mara.id}")
    assert html =~ "mara.voss@example.com"
    {:ok, _view, html} = live(conn, "#{@path}/#{foreign.id}")
    refute html =~ "Someone Else"
  end

  test "somebody who holds only orders cannot open customers", %{site: site, store: store} do
    %{id: id} = customer(store, "Mara Voss")
    orders = admin_conn(site, ["admin:dashboard:commerce:order"])

    for path <- [@path, "#{@path}/#{id}"] do
      assert {:error, {kind, %{to: to}}} = live(orders, path)
      assert kind in [:redirect, :live_redirect]
      refute to =~ "customers"
    end
  end

  test "the search finds by name, email, tag and city, and is never in the address", %{
    site: site,
    store: store
  } do
    customer(store, "Mara Voss", %{city: "Portland", country: "US", tag: "Cafe"})
    customer(store, "Ada Whitfield")
    view = list(admin_conn(site, @keeper))

    for text <- ["mara v", "MARA.VOSS@", "caf", "portl"] do
      html = filter(view, %{"q" => text})
      assert html =~ "mara.voss@example.com", "nothing for #{text}"
      refute html =~ "ada.whitfield@example.com"
    end

    assert filter(view, %{"q" => "%"}) =~ "No customer matches"
  end

  test "a saved view keeps the filters and never what was searched", %{site: site, store: store} do
    customer(store, "Mara Voss")
    view = list(admin_conn(site, @keeper))
    filter(view, %{"q" => "mara", "order" => "name"})
    view |> element("[data-testid=commerce-customers-view-save]") |> render_click()
    submit(view, "commerce-saved-view", %{"name" => "In order", "scope" => "store"})

    assert [kept] = MishkaCommerce.saved_views!("customers", by(store))
    refute inspect(kept.filters) =~ "mara"
    assert inspect(kept.filters) =~ "name"
  end

  test "hostile text in the search and the name is text", %{site: site, store: store} do
    customer(store, "<script>alert(1)</script>", %{email: "hostile@example.com"})
    view = list(admin_conn(site, @keeper))

    refute render(view) =~ "<script>alert(1)"
    assert filter(view, %{"q" => "'; drop table users; --"}) =~ "No customer matches"
    assert filter(view, %{"q" => "", "mail" => "' or 1=1"}) =~ "hostile@example.com"
  end

  test "those who take emails, and the names in order", %{site: site, store: store} do
    customer(store, "Zoe First", %{agreed: true})
    customer(store, "Ada Second")
    view = list(admin_conn(site, @keeper))

    html = filter(view, %{"mail" => "yes"})
    assert html =~ "zoe.first@"
    refute html =~ "ada.second@"

    html = filter(view, %{"mail" => "", "order" => "name"})
    assert before?(html, "ada.second@", "zoe.first@")
  end

  defp before?(html, one, other) do
    {at, _} = :binary.match(html, one)
    {later, _} = :binary.match(html, other)
    at < later
  end

  test "a customer is added by hand with their city, tag and answer", %{site: site, store: store} do
    Application.put_env(:mishka_commerce, :live_every, :timer.hours(1))
    on_exit(fn -> Application.put_env(:mishka_commerce, :live_every, 0) end)
    view = list(admin_conn(site, @keeper))
    view |> element("[data-testid=commerce-customers-add]") |> render_click()

    html =
      submit(view, "commerce-customer-add", %{
        "name" => "Ada Whitfield",
        "email" => "ada@example.com",
        "city" => "Leeds",
        "country" => "GB",
        "tag" => "Market",
        "agreed" => "true"
      })

    assert html =~ "is a customer now."
    assert Text.unmarked(html) =~ "Leeds, United Kingdom"

    assert [%{name: "Ada Whitfield", tags: ["Market"], takes_emails: true}] =
             MishkaCommerce.list_customers!([load: [:takes_emails]] ++ by(store))

    assert words(view, "commerce-customers-tile-all") =~ "1"
  end

  test "an email the store has already, and one that is none, are refused in words", %{
    site: site,
    store: store
  } do
    customer(store, "Mara Voss")
    view = list(admin_conn(site, @keeper))
    view |> element("[data-testid=commerce-customers-add]") |> render_click()

    html =
      submit(view, "commerce-customer-add", %{
        "name" => "Two",
        "email" => "MARA.VOSS@example.com"
      })

    assert html =~ "is the email of a customer you have already"

    html = submit(view, "commerce-customer-add", %{"name" => "Two", "email" => "no address"})
    assert html =~ "is not an email address"
    assert names(store) == ["Mara Voss"]
  end

  test "a tag goes on every picked customer, and Undo takes it off the ones who got it", %{
    site: site,
    store: store
  } do
    had = customer(store, "Mara Voss", %{tag: "Press"})
    new = customer(store, "Ada Whitfield")
    view = list(admin_conn(site, @keeper))

    view
    |> pick([had, new])
    |> element("[phx-click=bulk_action][phx-value-action=tag]")
    |> render_click()

    submit(view, "commerce-customers-tag", %{"tag" => "press"})

    tags = fn ->
      MishkaCommerce.list_customers!(by(store)) |> Map.new(&{&1.name, &1.tags})
    end

    assert tags.() == %{"Mara Voss" => ["Press"], "Ada Whitfield" => ["press"]}
    view |> element("[phx-click=gervaz_toast_undo]") |> render_click()
    at_rest(view)
    assert tags.() == %{"Mara Voss" => ["Press"], "Ada Whitfield" => []}
  end

  test "an Undo that comes too late for somebody says so", %{site: site, store: store} do
    mara = customer(store, "Mara Voss")
    ada = customer(store, "Ada Whitfield")
    view = list(admin_conn(site, @keeper))

    view
    |> pick([mara, ada])
    |> element("[phx-click=bulk_action][phx-value-action=tag]")
    |> render_click()

    submit(view, "commerce-customers-tag", %{"tag" => "press"})
    MishkaCommerce.merge_customer!(mara, ada.id, by(store))
    view |> element("[phx-click=gervaz_toast_undo]") |> render_click()
    assert at_rest(view) =~ "The tag could not be taken off everybody"
    assert %{tags: []} = MishkaCommerce.get_customer!(mara.id, by(store))
  end

  test "two picked customers are merged, and the window says what moves", %{
    site: site,
    store: store
  } do
    one = customer(store, "Mara Voss")
    two = customer(store, "Mara Guest", %{tag: "Cafe", city: "Bonn", country: "DE"})
    view = list(admin_conn(site, @keeper))

    view
    |> pick([one, two])
    |> element("[phx-click=bulk_action][phx-value-action=merge]")
    |> render_click()

    html = at_rest(view)
    assert html =~ "This cannot be taken back."
    assert html =~ "What moves from"

    submit(view, "commerce-customer-merge", %{
      "keep" => "one",
      "email_of" => "stays",
      "name_of" => "stays"
    })

    assert [_only] = MishkaCommerce.list_customers!(by(store))
  end

  test "two customers of different stores are not merged", %{conn: conn, store: store} do
    one = customer(store, "Mara Voss")
    two = customer(Test.store(), "Mara Too")
    view = list(conn)

    view
    |> pick([one, two])
    |> element("[phx-click=bulk_action][phx-value-action=merge]")
    |> render_click()

    assert render(view) =~ "buyers of different stores"
    refute has_element?(view, "#commerce-customer-merge form")
  end

  test "a new customer comes to the open page", %{site: site, store: store} do
    view = list(admin_conn(site, @keeper))
    customer(store, "Mara Voss")
    assert at_rest(view) =~ "mara.voss@example.com"
  end

  test "a master acting in one store adds to it", %{store: store} do
    master = AdminSite.acting(Test.actor(store, :master), store.site.id)
    opts = [actor: master, tenant: store.site.id]
    assert %{site_id: id} = MishkaCommerce.create_customer!(%{name: "A", email: "a@b.co"}, opts)
    assert id == store.site.id
  end

  defp credit(customer, currency, amount) do
    amount = Amount.of(currency, amount)
    {:ok, _line} = Buyers.refund_as_credit(customer, amount, Ash.UUID.generate())
    customer
  end

  # What stands in the list from the top, by name.
  defp order(view) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("[data-testid=commerce-customers-row]")
    |> Enum.map(&LazyHTML.text/1)
  end

  test "the view of store credit shows only who has some, and counts them", %{
    site: site,
    store: store
  } do
    store |> customer("Mara Voss") |> credit("USD", "18.00")
    customer(store, "Ada Whitfield")
    view = list(admin_conn(site, @keeper))
    assert words(view, "commerce-customers-found") == "2 customers"

    view
    |> element("[data-testid=commerce-customers-view]", "With store credit")
    |> render_click()

    at_rest(view)

    assert [mara] = order(view)
    assert mara =~ "Mara Voss"
    assert words(view, "commerce-customers-found") == "1 customer"
  end

  test "on All stores the most credit first goes currency by currency", %{conn: conn} do
    kiln = Test.store()
    dar = Test.store()
    owner = [tenant: dar.site.id, actor: Test.actor(dar, :owner)]
    MishkaCommerce.change_store_currency!(dar.profile, %{currency: "KWD"}, owner)
    kiln |> customer("Less Dollars") |> credit("USD", "9.00")
    dar |> customer("Few Dirham") |> credit("KWD", "0.500")
    kiln |> customer("Most Dollars") |> credit("USD", "25.00")
    dar |> customer("Many Dirham") |> credit("KWD", "6.000")
    customer(kiln, "Nothing Left")

    view = list(conn)
    filter(view, %{"order" => "credit"})

    assert [many, few, most, less, nothing] = order(view)
    assert many =~ "Many Dirham"
    assert few =~ "Few Dirham"
    assert most =~ "Most Dollars"
    assert less =~ "Less Dollars"
    assert nothing =~ "Nothing Left"
  end

  test "the merge is offered for two, and the picks are cleared after it", %{
    site: site,
    store: store
  } do
    one = customer(store, "Mara Voss")
    two = customer(store, "Mara Guest")
    view = list(admin_conn(site, @keeper))
    merge = "[phx-click=bulk_action][phx-value-action=merge]"

    pick(view, [one])
    refute has_element?(view, merge)
    pick(view, [two])
    view |> element(merge) |> render_click()

    submit(view, "commerce-customer-merge", %{
      "keep" => "one",
      "email_of" => "stays",
      "name_of" => "stays"
    })

    refute has_element?(view, merge)

    cleared =
      view
      |> element("[data-testid=commerce-customers-pick-none]")
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.attribute("phx-mounted")

    assert [js] = cleared
    assert js =~ "clear_selection"
    tell(view, "#commerce-customers", "clear_selection")
    refute has_element?(view, "[data-testid=commerce-customers-picked]")
  end

  test "a merge asked for by one alone says to pick two", %{site: site, store: store} do
    mara = customer(store, "Mara Voss")
    view = list(admin_conn(site, @keeper))
    send(view.pid, {:buyers_picked, :merge, [mara]})
    assert render(view) =~ "Pick the two that are one person."
  end

  defp typed(view, field, text) do
    tell(view, "#commerce-customer-add form", "relation_focus", %{"filter" => field})

    tell(view, "#commerce-customer-add form", "relation_search", %{
      "filter" => field,
      "value" => text
    })

    tell(view, "#commerce-customer-add form", "relation_close_dropdown", %{"filter" => field})
  end

  test "a country typed and not picked is taken when it is one, and refused when it is none", %{
    site: site,
    store: store
  } do
    view = list(admin_conn(site, @keeper))
    view |> element("[data-testid=commerce-customers-add]") |> render_click()
    at_rest(view)

    ada = %{"name" => "Ada Whitfield", "email" => "ada@example.com", "city" => "Kyoto"}
    typed(view, "country", "Atlantis")
    html = submit(view, "commerce-customer-add", ada)
    assert html =~ "is not in the list"
    assert names(store) == []

    typed(view, "country", " japan ")
    submit(view, "commerce-customer-add", ada)
    assert [%{country: "JP"}] = MishkaCommerce.list_customers!([load: [:country]] ++ by(store))
  end

  test "all that a row's tick stands in is known by its id, so picking it keeps the keyboard there",
       %{site: site, store: store} do
    %{id: id} = customer(store, "Mara Voss")
    view = list(admin_conn(site, @keeper))
    tick = "[phx-click=toggle_select][phx-value-id='#{id}']"
    assert has_element?(view, "[role=row][id] > a[id] + span[id] > label[id] > input[id]#{tick}")
    assert has_element?(view, "#commerce-customers-picked + div[id] #{tick}")
  end
end
