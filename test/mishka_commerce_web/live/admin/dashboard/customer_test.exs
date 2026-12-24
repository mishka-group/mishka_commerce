# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.CustomerTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import Ecto.Query, only: [from: 2]

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.{Amount, Events, Repo, Test}
  alias MishkaCommerce.Test.Hooks.Buyers, as: Parts
  alias MishkaCommerce.Test.World

  @moduletag :store
  @path "/admin/dashboard/commerce/customers/"
  @keeper ["admin:dashboard:commerce:customer"]

  defp by(store), do: [tenant: store.site.id, actor: Test.actor(store, @keeper)]

  defp customer(store, name, facts \\ %{}) do
    email = String.downcase(String.replace(name, " ", ".")) <> "@example.com"
    MishkaCommerce.create_customer!(Map.merge(%{name: name, email: email}, facts), by(store))
  end

  defp now(store, %{id: id}), do: MishkaCommerce.get_customer!(id, by(store))

  defp open(conn, %{id: id}) do
    {:ok, view, _html} = live(conn, @path <> id)
    at_rest(view)
    view
  end

  # A form tells the page, the page its lists: each is a message, and a render is answered after it.

  defp press(view, control) do
    view |> element("[data-testid=commerce-customer-#{control}]") |> render_click()
    at_rest(view)
  end

  defp fill(view, window, values) do
    view |> element("#commerce-customer-#{window} form") |> render_submit(%{"form" => values})
    at_rest(view)
  end

  defp answer(view, reason \\ nil) do
    values = if reason, do: %{"reason" => reason}, else: %{}
    role = if reason, do: "admin-question", else: "gervaz-question"
    view |> element("[data-role=#{role}] form") |> render_submit(values)
    at_rest(view)
  end

  setup %{site: site} = context do
    Map.merge(context, %{keeper: admin_conn(site, @keeper)})
  end

  test "the page says who they are, where they live and what they agreed to", %{
    keeper: keeper,
    store: store
  } do
    mara =
      customer(store, "Mara Voss", %{
        city: "Portland",
        country: "US",
        tag: "Cafe",
        agreed: true,
        phone: "+1 503 555"
      })

    view = open(keeper, mara)
    facts = words(view, "commerce-customer-facts")
    assert facts =~ "mara.voss@example.com"
    assert facts =~ "+1 503 555"
    assert facts =~ "Portland, United States"
    assert words(view, "commerce-customer-tags") =~ "Cafe"
    assert words(view, "commerce-customer-data-facts") =~ "Told to your team"
    assert words(view, "commerce-customer-balance") == "$0.00"
    assert words(view, "commerce-customer-history-card") =~ "Added by hand"
    assert words(view, "commerce-customer-site-facts") =~ "None yet"
  end

  test "a customer of another store, one that never was and a text that is no id are the same", %{
    keeper: keeper,
    store: store
  } do
    customer(store, "Mara Voss")
    theirs = customer(Test.store(), "Someone Else")

    for id <- [theirs.id, Ash.UUID.generate(), "' or 1=1"] do
      view = open(keeper, %{id: URI.encode(id, &URI.char_unreserved?/1)})
      assert words(view, "commerce-customer-not-here") =~ "This customer is not here"
      refute render(view) =~ "Someone Else"
    end
  end

  test "every day and time is the store's own", %{conn: conn} do
    tokyo = World.world() |> World.store(:tea, time_zone: "Asia/Tokyo") |> World.store()
    mara = customer(tokyo, "Mara Voss", %{agreed: true})
    credit = %{amount: Amount.of("USD", 5), source: :gift, reason: "A thank you"}
    MishkaCommerce.change_credit_by_hand!(mara.id, credit, by(tokyo))
    evening = ~U[2026-03-10 20:00:00.000000Z]

    for {table, fields} <- [
          {"mishka_commerce_customers", [:inserted_at]},
          {"mishka_commerce_consents", [:at]},
          {"mishka_commerce_store_credits", [:inserted_at]}
        ] do
      rows = from(r in table, where: r.site_id == type(^tokyo.site.id, Ecto.UUID))
      Repo.update_all(rows, set: Enum.map(fields, &{&1, evening}))
    end

    view = open(conn, mara)
    day = Localized.date(~D[2026-03-11])
    assert words(view, "commerce-customer-since") =~ day
    assert words(view, "commerce-customer-data-facts") =~ day

    assert view
           |> element("[data-testid=commerce-customer-credit-card] span[title*='Mar 11']")
           |> has_element?()
  end

  test "a master on All stores opens a customer of any store and works in it", %{conn: conn} do
    other = Test.store()
    theirs = customer(other, "Someone Else")
    view = open(conn, theirs)
    assert render(view) =~ other.site.name
    assert words(view, "commerce-customer-page") =~ ~r/Written to in ?English/
    assert words(view, "commerce-customer-notes-first") =~ "Press to add a note"

    press(view, "notes-first")
    fill(view, "note-form", %{"text" => "Calls on Mondays"})

    assert [%{text: "Calls on Mondays", site_id: site_id}] =
             MishkaCommerce.customer_notes!(theirs.id, by(other))

    assert site_id == other.site.id
  end

  test "credit is given and taken by hand, with a reason, and never below nothing", %{
    keeper: keeper,
    store: store
  } do
    mara = customer(store, "Mara Voss")
    view = open(keeper, mara)
    assert press(view, "credit-change") =~ "This cannot be taken back."

    assert fill(view, "credit-form", %{"way" => "add", "amount" => "18.50", "source" => "gift"}) =~
             "history is required"

    values = %{"way" => "add", "amount" => "18.50", "source" => "gift", "reason" => "A thank you"}
    html = fill(view, "credit-form", values)
    assert words(view, "commerce-customer-balance") == "$18.50"
    assert words(view, "commerce-customer-credit-card") =~ "A gift"
    assert html =~ "A thank you"

    assert press(view, "credit-change") =~ "To correct it, change the credit again."

    assert fill(view, "credit-form", %{"way" => "take", "amount" => "20", "reason" => "Too much"}) =~
             "is more than the balance, which is"

    fill(view, "credit-form", %{"way" => "take", "amount" => "8.50", "reason" => "Too much"})
    assert words(view, "commerce-customer-balance") == "$10.00"
  end

  test "what a browser sends of another customer's id is not used", %{
    keeper: keeper,
    store: store
  } do
    mara = customer(store, "Mara Voss")
    ada = customer(store, "Ada Whitfield")
    view = open(keeper, mara)
    press(view, "note-add")

    view
    |> element("#commerce-customer-note-form form")
    |> render_submit(%{"form" => %{"text" => "Mine", "customer_id" => ada.id}})

    at_rest(view)
    assert [%{text: "Mine"}] = MishkaCommerce.customer_notes!(mara.id, by(store))
    assert [] = MishkaCommerce.customer_notes!(ada.id, by(store))
  end

  test "a tag is added, comes off, and Undo puts it back", %{keeper: keeper, store: store} do
    mara = customer(store, "Mara Voss")
    view = open(keeper, mara)
    press(view, "tag-add")
    fill(view, "tag-form", %{"tag" => "Studio"})
    assert %{tags: ["Studio"]} = now(store, mara)

    press(view, "tag-add")
    assert fill(view, "tag-form", %{"tag" => "studio"}) =~ "is on this customer already"
    render_click(view, "close_window", %{"id" => "commerce-customer-tag-form"})

    press(view, "untag")
    assert %{tags: []} = now(store, mara)

    view
    |> element("[phx-click=gervaz_toast_undo]:last-of-type", "Undo")
    |> then(fn _button -> undo_last(view) end)

    assert %{tags: ["Studio"]} = now(store, mara)
  end

  defp undo_last(view) do
    id =
      view
      |> render()
      |> LazyHTML.from_document()
      |> LazyHTML.query("[phx-click=gervaz_toast_undo]")
      |> LazyHTML.attribute("phx-value-id")
      |> List.last()

    render_click(view, "gervaz_toast_undo", %{"id" => id})
    at_rest(view)
  end

  test "taking emails back is one press, and giving it asks whether they said yes", %{
    keeper: keeper,
    store: store
  } do
    mara = customer(store, "Mara Voss", %{agreed: true})
    view = open(keeper, mara)
    press(view, "emails")
    at_rest(view)
    assert words(view, "commerce-customer-data-facts") =~ "Taken back on"

    assert press(view, "emails") =~ "say yes to emails?"
    answer(view)
    assert words(view, "commerce-customer-data-facts") =~ "Yes, since"
  end

  test "a block asks why, shows it, and is lifted", %{keeper: keeper, store: store} do
    mara = customer(store, "Mara Voss")
    view = open(keeper, mara)
    press(view, "block")
    assert answer(view, "") =~ "Please say why"
    refute now(store, mara).blocked

    answer(view, "Three parcels refused")
    assert words(view, "commerce-customer-blocked") =~ "Three parcels refused"
    assert %{blocked: true} = now(store, mara)

    press(view, "lift-block")
    at_rest(view)
    assert %{blocked: false, block_reason: nil} = now(store, mara)
    refute words(view, "commerce-customer-blocked")
  end

  test "a press on somebody who was merged away meanwhile changes nothing and opens who stayed",
       %{
         keeper: keeper,
         store: store
       } do
    mara = customer(store, "Mara Voss", %{tag: "Press"})
    ada = customer(store, "Ada Whitfield")
    view = open(keeper, mara)
    view |> element("[phx-click=live_hold]") |> render_click()
    MishkaCommerce.merge_customer!(ada, mara.id, by(store))

    view |> element("[data-testid=commerce-customer-untag]") |> render_click()
    assert_redirect(view, @path <> ada.id)
    assert %{tags: ["Press"]} = now(store, ada)
  end

  test "a tax number has to fit the country, and no tax asks why", %{keeper: keeper, store: store} do
    mara = customer(store, "Mara Voss", %{city: "Bonn", country: "DE"})
    view = open(keeper, mara)
    press(view, "tax-edit")
    assert fill(view, "tax-form", %{"tax_number" => "12"}) =~ "does not look like a tax number"
    fill(view, "tax-form", %{"tax_number" => "de123456789"})
    assert words(view, "commerce-customer-tax-facts") =~ "DE123456789"
    assert words(view, "commerce-customer-tax-fit") =~ "Looks right for Germany"

    press(view, "tax-edit")
    fill(view, "tax-form", %{"tax_number" => ""})
    assert %{tax_number: nil} = now(store, mara)

    press(view, "no-tax")
    answer(view, "A school")
    assert %{no_tax: true, no_tax_reason: "A school"} = now(store, mara)
    press(view, "no-tax")
    at_rest(view)
    assert %{no_tax: false} = now(store, mara)
  end

  test "an address needs a street or a city, and marks neither as required", %{
    keeper: keeper,
    store: store
  } do
    view = open(keeper, customer(store, "Mara Voss"))
    html = press(view, "address-add")
    assert html =~ "A street or a city is needed."
    refute has_element?(view, "#commerce-customer-address-form [name='form[city]'][required]")
    refute words_of_label(html, "city") =~ "*"

    fill(view, "address-form", %{"line1" => "1 First", "city" => "", "country" => "GB"})
    assert words(view, "commerce-customer-addresses-card") =~ "1 First"
  end

  defp words_of_label(html, field) do
    document = LazyHTML.from_document(html)
    [id] = document |> LazyHTML.query("[name='form[#{field}]']") |> LazyHTML.attribute("id")
    document |> LazyHTML.query("label[for='#{id}']") |> LazyHTML.text()
  end

  test "an address is added, changed and removed", %{keeper: keeper, store: store} do
    mara = customer(store, "Mara Voss")
    view = open(keeper, mara)
    press(view, "address-add")

    values = %{
      "line1" => "1 First",
      "city" => "Leeds",
      "country" => "GB",
      "postcode" => "ls1 1aa"
    }

    fill(view, "address-form", values)
    assert words(view, "commerce-customer-addresses-card") =~ "1 First, LS1 1AA Leeds"

    view |> element("[data-opens=commerce-customer-address-form]") |> render_click()
    at_rest(view)
    fill(view, "address-form", %{values | "line1" => "2 Second"})
    assert words(view, "commerce-customer-addresses-card") =~ "2 Second"

    view
    |> element("[data-testid=commerce-customer-addresses-card] [phx-value-question=remove]")
    |> render_click()

    assert render(view) =~ "The orders that went there keep it."
    answer(view)
    assert words(view, "commerce-customer-addresses-card") =~ "No address yet"
  end

  test "their details are changed, and a save over somebody else's is refused", %{
    keeper: keeper,
    store: store
  } do
    mara = customer(store, "Mara Voss")
    view = open(keeper, mara)
    press(view, "edit")
    MishkaCommerce.update_customer!(now(store, mara), %{name: "Mara V."}, by(store))

    html = fill(view, "edit", %{"name" => "Mine", "email" => "mara.voss@example.com"})
    assert html =~ "Somebody else saved this while you had it open."
    assert %{name: "Mara V."} = now(store, mara)
  end

  test "a merge picks the other one, says what moves and is final; the old link opens who stayed",
       %{keeper: keeper, store: store} do
    mara = customer(store, "Mara Voss")
    guest = customer(store, "Mara Guest", %{tag: "Press"})
    view = open(keeper, mara)
    assert press(view, "merge") =~ "This cannot be taken back."

    view
    |> element("#commerce-customer-merge form")
    |> render_change(%{"_target" => ["form", "other_id"], "form" => %{"other_id" => guest.id}})

    assert at_rest(view) =~ "What moves from"

    fill(view, "merge", %{
      "other_id" => guest.id,
      "keep" => "one",
      "email_of" => "stays",
      "name_of" => "stays"
    })

    assert %{tags: ["Press"], merged_into_id: nil} = now(store, mara)
    assert words(view, "commerce-customer-merged") =~ "mara.guest@example.com"

    assert {:error, {:live_redirect, %{to: to}}} = live(keeper, @path <> guest.id)
    assert to == @path <> mara.id
  end

  test "a customer of another store cannot be merged in by sending its id", %{
    keeper: keeper,
    store: store
  } do
    mara = customer(store, "Mara Voss")
    other = Test.store()
    theirs = customer(other, "Someone Else")
    view = open(keeper, mara)
    press(view, "merge")

    html =
      fill(view, "merge", %{
        "other_id" => theirs.id,
        "keep" => "one",
        "email_of" => "stays",
        "name_of" => "stays"
      })

    refute html =~ "Someone Else"
    assert %{merged_into_id: nil} = now(other, theirs)
  end

  defp part(place), do: "test." <> String.replace(place, ":", "_")

  test "a plugin's part is drawn in each place, for the store it is on in", %{
    keeper: keeper,
    store: store
  } do
    mara = customer(store, "Mara Voss")
    refute render(open(keeper, mara)) =~ "Part of"
    Enum.each(Parts.all(), &Test.plug_in(store, &1))
    html = render(open(keeper, mara))

    for place <- [
          Events.customer_actions(),
          Events.customer_tiles(),
          Events.customer_main(),
          Events.customer_credit(),
          Events.customer_timeline(),
          Events.customer_side()
        ] do
      assert html =~ "Part of #{part(place)} for #{mara.id}"
    end

    {:ok, view, _html} = live(keeper, "/admin/dashboard/commerce/customers")
    assert render(view) =~ "Part of #{part(Events.customers_tiles())}"
    assert render(view) =~ "Part of #{part(Events.customers_groups())}"
  end

  test "a plugin's button in the head runs what it handles", %{keeper: keeper, store: store} do
    mara = customer(store, "Mara Voss")
    Test.plug_in(store, MishkaCommerce.Test.Hooks.CustomerAction)
    view = open(keeper, mara)

    view |> element("[data-testid='commerce-part-test.customer_action']") |> render_click()
    assert render(view) =~ "Printed #{mara.id}"
  end

  test "an address is kept as it was, and says so, when the country typed is none", %{
    keeper: keeper,
    store: store
  } do
    mara = customer(store, "Mara Voss", %{city: "Bonn", country: "DE"})
    view = open(keeper, mara)
    view |> element("[data-opens=commerce-customer-address-form]") |> render_click()
    at_rest(view)

    form = "#commerce-customer-address-form form"
    tell(view, form, "relation_focus", %{"filter" => "country"})
    tell(view, form, "relation_search", %{"filter" => "country", "value" => "Germ"})
    html = fill(view, "address-form", %{"city" => "Berlin"})

    assert html =~ "is not in the list"
    refute html =~ "The address is saved."
    assert %{city: "Bonn"} = MishkaCommerce.get_customer!(mara.id, [load: [:city]] ++ by(store))
  end

  test "who did it is told by email to who may read the users, and as a colleague to other staff",
       %{
         site: site,
         store: store
       } do
    colleague = Test.actor(store, @keeper)
    as = [tenant: site.id, actor: colleague]
    facts = %{name: "Mara Voss", email: "mara@example.com", agreed: true, tag: "Cafe"}
    mara = MishkaCommerce.create_customer!(facts, as)
    MishkaCommerce.note_customer!(mara.id, "Rings twice", as)

    MishkaCommerce.change_credit_by_hand!(
      mara.id,
      %{amount: Amount.of("USD", 5), source: :gift, reason: "Thanks"},
      as
    )

    users = @keeper ++ ["admin:dashboard:user"]

    email = to_string(colleague.email)

    for {holds, by, who} <- [
          {@keeper, "By a colleague", "A colleague"},
          {users, "By #{email}", email}
        ] do
      view = open(admin_conn(site, holds), mara)

      for card <- ["history-card", "credit-card", "tags-card"],
          do: assert(words(view, "commerce-customer-#{card}") =~ by, card)

      assert words(view, "commerce-customer-data-facts") =~ who
      refute words(view, "commerce-customer-history-card") =~ "Added by your team"
      assert render(view) =~ email == (who == email)
    end
  end

  test "the history says which details changed and which tag, and never what was typed", %{
    keeper: keeper,
    store: store
  } do
    mara = customer(store, "Mara Voss")
    mara = MishkaCommerce.update_customer!(mara, %{phone: "+44 7000 123"}, by(store))
    mara = MishkaCommerce.tag_customer!(mara, "Studio", by(store))
    MishkaCommerce.untag_customer!(mara, "studio", by(store))

    history = keeper |> open(mara) |> words("commerce-customer-history-card")
    assert history =~ "Phone"
    assert history =~ ~s(Got the tag "Studio")
    assert history =~ ~s(The tag "Studio" was removed)
    refute history =~ "7000"
  end

  test "another address is made the one parcels go to from its row", %{
    keeper: keeper,
    store: store
  } do
    mara = customer(store, "Mara Voss", %{city: "Bonn", country: "DE"})
    MishkaCommerce.add_address!(mara.id, %{city: "Leeds", country: "GB"}, by(store))
    view = open(keeper, mara)
    assert words(view, "commerce-customer-facts") =~ "Bonn, Germany"

    view |> element("button", "Send parcels here") |> render_click()
    at_rest(view)

    assert words(view, "commerce-customer-facts") =~ "Leeds, United Kingdom"
  end

  test "each part of an address keeps its own direction", %{keeper: keeper, store: store} do
    mara = customer(store, "Mara Voss")
    street = "شارع الملك"
    values = %{line1: street, city: "دبي", postcode: "12345", country: "AE"}
    MishkaCommerce.add_address!(mara.id, values, by(store))

    html = keeper |> open(mara) |> render()
    for part <- [street, "دبي", "12345"], do: assert(html =~ "\u2068#{part}\u2069")
  end
end
