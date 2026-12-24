# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.CartsTest do
  @moduledoc "The page of left carts as a person of the store uses it."

  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Carts, only: [pages_of_the_shop: 1]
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
end
