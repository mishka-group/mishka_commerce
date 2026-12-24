# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.CartControllerTest do
  @moduledoc """
  The presses of a browser with no script, and the way back from the page of a provider: each answers with where to go on, and draws nothing.
  """

  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`),
  # and a block is a module of the node.
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Carts
  import MishkaCommerce.Test.Stock, only: [stocked: 3]
  import MishkaCommerce.Test.Storefront, only: [shop_pages: 2]
  import MishkaCommerce.Test.World, only: [site_id: 1, switch: 3]
  import Plug.Conn, only: [get_resp_header: 2]

  alias MishkaCmsCore.Runtime.VisitorKey
  alias MishkaCommerce.Carts.Cart
  alias MishkaCommerce.Carts.Hooks.SignedIn
  alias MishkaCommerce.Pay.Checkout
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.{Buyers, Catalogue, Delivery, Orders, Pay, Provider, World}

  @moduletag :store

  setup %{store: store} do
    world =
      %World{here: :here, stores: %{here: store}}
      |> Catalogue.live(:mug, price: "28.00")
      |> stocked(:mug, 5)
      |> Catalogue.live(:bowl, price: "10.00")
      |> stocked(:bowl, 5)
      |> Delivery.zone(:home, ["US"])
      |> Delivery.rate(:post, :home, name: "Post", price: "6")
      |> Pay.connected("stripe", mode: :live)
      |> switch("provider_tax", false)
      |> Orders.real()
      |> pages_of_the_shop()

    conn = MishkaCmsCore.Test.Admin.build_conn_for_host() |> get("/commerce/checkout/return")
    %{conn: again(conn), world: comes_from(world, conn)}
  end

  defp comes_from(world, conn) do
    things = Map.merge(world.things, %{{:key, :this} => VisitorKey.of(conn), browser: :this})
    %{world | things: things}
  end

  defp again(conn) do
    fresh = conn |> recycle() |> Map.put(:host, "localhost")
    Map.update!(fresh, :req_headers, &[{"host", "localhost"} | List.keydelete(&1, "host", 0)])
  end

  defp told(conn, kind), do: Phoenix.Flash.get(conn.assigns.flash, kind)

  defp led(conn) do
    assert conn.status == 303
    refute conn.resp_body =~ ~r/<(h1|form|main|style)/
    assert ["no-store"] = get_resp_header(conn, "cache-control")
    [location] = get_resp_header(conn, "location")
    location
  end

  test "what is put in lies in the cart of this browser, and the buyer reads so", context do
    conn = post(context.conn, "/commerce/cart/add", line(context.world, :mug, 2))
    assert led(conn) == "/shop/cart"
    assert told(conn, :info) == "In your cart"
    assert %{units: 2, total: "$56.00"} = cart(context.world)

    more = conn |> again() |> post("/commerce/cart/add", line(context.world, :mug, 9))
    assert led(more) == "/shop/cart"
    assert told(more, :error) =~ "not that many left"
    assert %{units: 2} = cart(context.world)
  end

  test "a price, a cart or a customer in what is sent is not read", context do
    theirs = context.world |> browser(:other) |> adds(:mug)
    [%{id: other}] = carts(theirs)

    forged = %{
      "price" => "0.01",
      "unit_price" => "0.01",
      "currency" => "JPY",
      "cart_id" => other,
      "customer_id" => Ash.UUIDv7.generate(),
      "site_id" => Ash.UUIDv7.generate()
    }

    typed = context.world |> line(:mug, 1) |> Map.merge(forged)
    assert context.conn |> post("/commerce/cart/add", typed) |> led() == "/shop/cart"
    assert %{units: 1, total: "$28.00"} = cart(context.world)
    assert %{units: 1} = cart(theirs)
  end

  test "what makes no sense is refused with a sentence, and never breaks", context do
    for typed <- [%{}, %{"variant_id" => "x"}, %{"variant_id" => %{"a" => "b"}, "quantity" => []}] do
      conn = post(context.conn, "/commerce/cart/add", typed)
      assert led(conn) == "/shop/cart"
      assert "" <> _sentence = told(conn, :error)
    end

    assert context.conn |> post("/commerce/checkout/pay", %{"way" => %{}, "seen" => []}) |> led() ==
             "/shop/checkout"
  end

  test "a cart is paid with no script, and the way back shows it to this browser alone",
       context do
    provider = Provider.start()
    world = context.world |> adds(:mug) |> writes()
    %{seen: seen, pay_ways: [%{key: way} | _more]} = cart(world, :checkout)
    conn = post(context.conn, "/commerce/checkout/pay", %{"way" => way, "seen" => seen})
    assert "https://" <> _page = led(conn)
    [%{checkout_id: id}] = Ash.read!(Checkout, tenant: site_id(world), authorize?: false)
    Provider.pay(provider, id)
    assert conn |> again() |> get("/commerce/checkout/return") |> led() == "/shop/checkout/thanks"

    stranger = MishkaCmsCore.Test.Admin.build_conn_for_host()
    assert stranger |> get("/commerce/checkout/return") |> led() == "/shop/checkout"
    assert stranger |> get("/commerce/checkout/cancel") |> led() == "/shop/checkout"
  end

  defp signs_in(conn, user) do
    {:ok, token, _claims} = AshAuthentication.Jwt.token_for_user(user, %{}, tenant: user.site_id)
    user = Ash.Resource.put_metadata(user, :token, token)

    conn
    |> again()
    |> Plug.Test.init_test_session(Plug.Conn.get_session(conn))
    |> AshAuthentication.Plug.Helpers.store_in_session(user)
    |> get("/commerce/checkout/return")
  end

  test "a guest who signs in finds their cart in their account, on this browser and on the next",
       context do
    Test.plug_in(SignedIn)
    account = context.world |> browser(:tablet) |> Buyers.account(:mara) |> adds(:bowl)

    guest = post(context.conn, "/commerce/cart/add", line(context.world, :mug, 2))
    mara = signs_in(guest, World.person(account))
    refute VisitorKey.hash(VisitorKey.of(mara)) == VisitorKey.hash(VisitorKey.of(guest))

    assert %{units: 3} = cart(account)
    assert %{units: 0} = cart(context.world)

    more = mara |> again() |> post("/commerce/cart/add", line(context.world, :mug, 1))
    assert led(more) == "/shop/cart"
    assert %{units: 4} = cart(account)
    assert [_theirs] = for(cart <- carts(account), cart.state == :open, do: cart)
  end

  test "a shop whose cart has no page leads to the shop, and sells nothing", context do
    shop_pages(context.world, without: ["commerce:cart"])
    conn = post(context.conn, "/commerce/cart/add", line(context.world, :mug, 1))
    assert led(conn) == "/shop"
    assert carts(context.world) == []
  end

  defp carts(world), do: Ash.read!(Cart, tenant: site_id(world), authorize?: false)
end
