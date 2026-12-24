# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.CartsTest do
  @moduledoc "The page of left carts as a person of the store uses it."

  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Carts, only: [pages_of_the_shop: 1]
  import MishkaCommerce.Test.World, only: [thing: 2]
  import MishkaCommerce.Test.Offers, only: [discount: 3]
  import MishkaCommerce.Test.Stock, only: [stocked: 3]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Carts.{Cart, CartLine, CartReminder, Recovery}
  alias MishkaCommerce.Mail.{Letter, Templates}
  alias MishkaCommerce.Test.{Catalogue, World}

  @moduletag :store
  @path "/admin/dashboard/commerce/carts"
  @seller ["admin:dashboard:commerce:order"]

  setup %{site: site, store: store} = context do
    world =
      %World{here: :here, stores: %{here: store}}
      |> Catalogue.live(:mug, price: "28.00")
      |> stocked(:mug, 50)
      |> pages_of_the_shop()

    mug = Catalogue.variant(world, :mug)
    Map.merge(context, %{seller: admin_conn(site, @seller), store: Map.put(store, :mug, mug)})
  end

  defp cart(store, email, facts \\ %{}) do
    left = DateTime.add(DateTime.utc_now(), -3, :hour)

    known = %{
      site_id: store.site.id,
      visitor: Ecto.UUID.generate(),
      language: "en",
      email: email,
      name: facts[:name],
      stage: :payment,
      agreed_to: "Send me news and offers by email",
      writes: email != nil,
      units: 2,
      goods_worth: Amount.of("USD", 56),
      left_at: left,
      updated_at: left
    }

    cart = Ash.Seed.seed!(Cart, Map.merge(known, facts), tenant: store.site.id)

    Ash.Seed.seed!(
      CartLine,
      %{
        site_id: store.site.id,
        cart_id: cart.id,
        variant_id: store.mug.id,
        name: facts[:holds] || "Stoneware mug",
        price: Amount.of("USD", 28),
        quantity: 2
      },
      tenant: store.site.id
    )

    cart
  end

  defp open(conn) do
    {:ok, view, _html} = live(conn, @path)
    at_rest(view)
    view
  end

  defp one(conn, id) do
    {:ok, view, _html} = live(conn, "#{@path}/#{id}")
    at_rest(view)
    view
  end

  defp seen(view, testid), do: view |> element("[data-testid=#{testid}]") |> render()

  defp press(view, testid) do
    view |> element("[data-testid=#{testid}]") |> render_click()
    at_rest(view)
  end

  defp row(view, event, %{id: id}) do
    send(view.pid, {:row_action, event, %{"id" => id}})
    at_rest(view)
  end

  defp agree(view) do
    view |> element("[data-role=gervaz-question] form") |> render_submit(%{})
    at_rest(view)
  end

  defp all(resource, store), do: Ash.read!(resource, tenant: store.site.id, authorize?: false)

  test "a store sees its own left carts, what they are worth and where they stopped", context do
    %{store: store, seller: seller} = context
    cart(store, "mara@example.com", %{name: "Mara Lindqvist"})
    cart(store, nil, %{stage: :cart, holds: "Linen apron"})
    cart(store, "here@example.com", %{left_at: nil})

    view = open(seller)
    html = render(view)
    assert html =~ "Mara Lindqvist"
    assert html =~ "Linen apron"
    assert html =~ "gave no email"
    refute html =~ "here@example.com"
    assert seen(view, "commerce-carts-tile-open") =~ "$112.00"
    assert seen(view, "commerce-carts-tile-left") =~ "2"
    assert seen(view, "commerce-carts-stop-payment") =~ "1"
    assert seen(view, "commerce-carts-remind-all") =~ "Remind 1 buyer"
  end

  test "a reminder is asked for once, goes, and the row says so", context do
    %{store: store, seller: seller} = context
    mara = cart(store, "mara@example.com", %{name: "Mara Lindqvist"})
    view = open(seller)
    row(view, "remind", mara)
    assert render(view) =~ "Send a reminder to"
    assert all(CartReminder, store) == []

    agree(view)
    assert [%{nth: 1, by: :person}] = all(CartReminder, store)
    assert [%{cart_id: id}] = all(Letter, store)
    assert id == mara.id
    assert render(view) =~ "Reminder sent"
    assert seen(view, "commerce-carts-tile-reminded") =~ "1"
  end

  test "every buyer who can be reminded is, by one press", context do
    %{store: store, seller: seller} = context
    cart(store, "a@example.com")
    cart(store, "b@example.com")
    cart(store, "c@example.com", %{agreed_to: nil, writes: false})
    view = open(seller)
    press(view, "commerce-carts-remind-all")
    agree(view)
    assert length(all(CartReminder, store)) == 2
    assert seen(view, "commerce-carts-remind-all") =~ "Nobody to remind"
  end

  test "the rule of the store is changed here, and it is the switch of the email", context do
    %{store: %{site: %{id: site_id}} = _store, site: site} = context

    seller =
      admin_conn(
        site,
        @seller ++ ["admin:dashboard:commerce:settings", "admin:dashboard:commerce:storefront"]
      )

    view = open(seller)
    before = hd(Recovery.steps(site_id)).switched?
    press(view, "commerce-carts-cart1")
    assert hd(Recovery.steps(site_id)).switched? != before
    assert %{on: on?} = Templates.of("cart1", site_id)
    assert on? != before
  end

  test "a cart is deleted with its email, once that is said yes to", context do
    %{store: store, seller: seller} = context
    mara = cart(store, "mara@example.com")
    view = open(seller)
    row(view, "remove", mara)
    assert [_still] = all(Cart, store)
    agree(view)
    assert all(Cart, store) == []
  end

  test "who may not see orders finds no page", %{site: site} do
    conn = admin_conn(site, ["admin:dashboard:commerce:catalogue"])
    assert {:error, {_kind, %{to: _elsewhere}}} = live(conn, @path)
  end

  test "a master reads every store, and changes the rule of none", context do
    %{store: store, conn: master} = context
    cart(store, "mara@example.com", %{name: "Mara Lindqvist"})
    view = open(master)

    assert render(view) =~ "Mara Lindqvist"
    assert has_element?(view, "[data-testid=commerce-carts-reminders-each]")
    refute has_element?(view, "[data-testid=commerce-carts-cart1]")
  end

  describe "one cart" do
    test "says how far they came, what is in it and why they may have left", context do
      %{store: store, seller: seller} = context
      facts = %{name: "Mara Lindqvist", code: "NOPE", stage: :payment}
      %{id: id} = cart(store, "mara@example.com", facts)
      view = one(seller, id)

      assert seen(view, "commerce-cart-head") =~ "Cart of Mara Lindqvist"
      assert seen(view, "commerce-cart-pill") =~ "No reminder yet"
      steps = seen(view, "commerce-cart-steps")
      assert steps =~ "mara@example.com" and steps =~ "opened, not paid"
      assert seen(view, "commerce-cart-line") =~ "in stock"
      assert seen(view, "commerce-cart-sums") =~ "$56.00"
      why = seen(view, "commerce-cart-why")
      assert why =~ "Typed the code NOPE, and it did not work"
      assert why =~ "Stopped at the payment"
      assert has_element?(open(seller), "a[href='#{@path}/#{id}']")
    end

    test "a reminder is asked for once, and what happened says so", context do
      %{store: store, seller: seller} = context
      %{id: id} = cart(store, "mara@example.com", %{name: "Mara Lindqvist"})
      view = one(seller, id)
      press(view, "commerce-cart-remind")
      assert all(CartReminder, store) == []

      agree(view)
      assert [%{cart_id: ^id, by: :person}] = all(CartReminder, store)
      assert seen(view, "commerce-cart-happened") =~ "A person of the store sent a reminder"
      assert seen(view, "commerce-cart-pill") =~ "Reminder sent"
    end

    test "the reminder goes with a code that works, and with no other", context do
      %{store: store, seller: seller} = context
      world = %World{here: :here, stores: %{here: store}} |> discount(:spring, percent: 10)
      %{code: code} = thing(world, :spring)
      %{id: id} = cart(store, "mara@example.com", %{name: "Mara Lindqvist"})
      view = one(seller, id)
      press(view, "commerce-cart-with-code")

      form = element(view, "#commerce-cart-code form")
      assert render(form) =~ code
      render_submit(form, %{"form" => %{"code" => "GONE"}})
      at_rest(view)
      assert all(CartReminder, store) == []

      view
      |> element("#commerce-cart-code form")
      |> render_submit(%{"form" => %{"code" => code}})

      at_rest(view)
      assert [%{cart_id: ^id, code: ^code}] = all(CartReminder, store)
      assert seen(view, "commerce-cart-happened") =~ code
    end

    test "a visitor with no email is not written to, and their cart can be deleted", context do
      %{store: store, seller: seller} = context
      %{id: id} = cart(store, nil, %{stage: :cart})
      view = one(seller, id)
      refute has_element?(view, "[data-testid=commerce-cart-remind]")
      assert seen(view, "commerce-cart-win") =~ "Nothing can be sent."
      assert seen(view, "commerce-cart-why") =~ "Looked and left"

      press(view, "commerce-cart-delete")
      view |> element("[data-role=gervaz-question] form") |> render_submit(%{})
      assert_redirect(view, @path)
      assert all(Cart, store) == []
    end

    test "a cart of another store is not here, and a master reads it", context do
      %{store: store, seller: seller, conn: master} = context
      other = Map.put(MishkaCommerce.Test.store(), :mug, %{id: Ecto.UUID.generate()})
      %{id: id} = cart(other, "ana@example.com", %{name: "Ana Prado"})
      refute render(one(seller, id)) =~ "Ana Prado"
      assert has_element?(one(seller, id), "[data-testid=commerce-cart-not-here]")
      assert has_element?(one(seller, "no-id"), "[data-testid=commerce-cart-not-here]")
      assert render(one(master, id)) =~ "Cart of Ana Prado"
      assert store.site.id != other.site.id
    end
  end
end
