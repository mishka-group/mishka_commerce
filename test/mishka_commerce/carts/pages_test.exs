# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.PagesTest do
  @moduledoc """
  The pages of buying, open in a browser as the CMS compiles and draws them. A compiled page is a module of the whole node, so it is
  `async: false`.
  """

  use MishkaCommerce.Test.Case, async: false

  import MishkaCommerce.Test.{Carts, Catalogue, Delivery}
  import MishkaCommerce.ConnCase, only: [at_rest: 1]
  import MishkaCommerce.Test.Pay, only: [connected: 3]
  import MishkaCommerce.Test.Stock, except: [shop: 1]
  import MishkaCommerce.Test.Storefront, only: [translated: 4]
  import Phoenix.LiveViewTest, except: [live: 2, live: 3]

  alias MishkaCmsCore.Runtime.PageDraft
  alias MishkaCommerce.Hooks.Doctor
  alias MishkaCommerce.Pay.Checkout
  alias MishkaCommerce.Storefront.Hooks.Needs
  alias MishkaCommerce.Storefront.{Kit, Pages}
  alias MishkaCommerce.Test.{Orders, Provider}
  alias MishkaCommerce.VisitorPage

  require Ash.Query

  @moduletag :integration

  @where %{
    "country" => "US",
    "name" => "Mara Lindqvist",
    "line1" => "12 Pottery Lane",
    "city" => "Portland",
    "region" => "OR",
    "postcode" => "97214"
  }

  defp shop(facts \\ []) do
    world()
    |> store(:plain, [home_country: "US"] ++ facts)
    |> live(:mug, price: "28.00")
    |> stocked(:mug, 5)
    |> zone(:home, ["US"])
    |> rate(:post, :home, name: "Post", price: "6")
    |> connected("stripe", mode: :live)
    |> switch("provider_tax", false)
    |> Orders.real()
    |> pages_of_the_shop()
    |> browser(:phone)
  end

  defp opens(world, record, params \\ %{}, opts \\ []) do
    page =
      world |> site_id() |> Pages.all() |> Enum.find(&(&1.record == record)) |> Map.fetch!(:page)

    asked = [params: params, visitor_key: key(world), user: person(world)]
    {:ok, view, _html} = VisitorPage.open(world, page, asked ++ opts)
    view
  end

  defp text(view, selector), do: view |> element(selector) |> render() |> strip()
  defp strip(html), do: html |> LazyHTML.from_fragment() |> LazyHTML.text() |> String.trim()

  test "a card puts one in with one press, and the icon counts it" do
    world = shop()
    view = opens(world, "commerce:shop")
    refute has_element?(view, "[data-role=commerce-cart-units]")

    view |> element("[data-role=commerce-buy] form") |> render_submit()
    assert text(view, "[data-role=commerce-told]") == "In your cart"
    assert text(view, "[data-role=commerce-cart-units]") == "1"
    assert %{units: 1} = cart(world)

    form = view |> element("[data-role=commerce-buy] form") |> render()
    assert form =~ ~s(method="post") and form =~ ~s(action="/commerce/cart/add")
  end

  test "a product with choices leads from its card to its page, and there the chosen one goes in" do
    world =
      shop()
      |> live(:shirt,
        price: nil,
        options: [%{name: "Size", values: ["S", "L"]}],
        variants: [
          %{option_values: %{"Size" => "S"}, price: "20.00"},
          %{option_values: %{"Size" => "L"}, price: "24.00"}
        ]
      )
      |> stocked({:shirt, %{"Size" => "S"}}, 3)
      |> stocked({:shirt, %{"Size" => "L"}}, 3)

    view = opens(world, "commerce:shop")
    assert has_element?(view, "[data-role=commerce-buy] a", "Choose")

    %{texts: [%{slug: slug} | _more]} =
      Ash.load!(thing(world, :shirt), :texts, tenant: site_id(world), authorize?: false)

    large = variant(world, :shirt, %{"Size" => "L"}).id
    view = opens(world, "commerce:product", %{"slug" => slug, "variant" => large})
    view |> element("[data-role=commerce-buy] form") |> render_submit(%{"quantity" => "2"})
    assert %{total: "$48.00", lines: [%{id: ^large, quantity: 2}]} = cart(world)
  end

  test "the page of the cart changes units, takes out and counts a code, all of it at once" do
    world = shop() |> adds(:mug, 2)
    view = opens(world, "commerce:cart")
    assert text(view, "[data-role=commerce-total]") == "$56.00"

    view |> element("[data-role=commerce-cart-line] button", "+") |> render_click()
    assert text(view, "[data-role=commerce-total]") == "$84.00"
    assert text(view, "[data-role=commerce-cart] [role=status]") == "Your cart is up to date"

    view |> element("[data-role=commerce-cart-code] form") |> render_submit(%{"code" => "NOPE"})
    assert has_element?(view, "[data-role=commerce-cart-code] [role=alert]")
    assert has_element?(view, "#commerce-code-form input[value=NOPE]")
    refute has_element?(view, "[data-role=commerce-cart] > [role=status]")

    view |> element("[data-role=commerce-cart-line] button", "Take out") |> render_click()
    assert has_element?(view, "[data-role=commerce-cart-empty]")
    refute has_element?(view, "[data-role=commerce-cart-summary]")
  end

  test "a buyer goes through the checkout, and the press to pay leaves for the page of the provider" do
    world = shop() |> adds(:mug)
    provider = Provider.start()
    Process.flag(:trap_exit, true)
    view = opens(world, "commerce:checkout")

    view
    |> element("[data-role=commerce-checkout-contact] form")
    |> render_change(%{"email" => "mara"})

    assert has_element?(view, "[data-role=commerce-checkout-contact] input[aria-invalid=true]")

    view
    |> element("[data-role=commerce-checkout-contact] form")
    |> render_change(%{"email" => "mara@example.com"})

    refute has_element?(view, "[data-role=commerce-checkout-contact] input[aria-invalid=true]")

    view
    |> element("[data-role=commerce-checkout-address] form")
    |> render_change(%{"place" => @where})

    assert text(view, "[data-role=commerce-total]") == "$34.00"

    view |> element("[data-role=commerce-checkout-pay] form") |> render_submit()
    {address, _flash} = assert_redirect(view, 5_000)
    assert address =~ "https://"

    [%{checkout_id: id}] = Ash.read!(Checkout, tenant: site_id(world), authorize?: false)
    assert Provider.now(provider).pages[id].amount == 3400

    Provider.pay(provider, id)
    assert has_element?(opens(world, "commerce:checkout"), "[data-role=commerce-checkout-pay]")
    thanks = opens(world, "commerce:thanks")
    refute has_element?(thanks, "[data-role=commerce-order-number]")

    assert "/shop/checkout/thanks" = MishkaCommerce.Carts.Paying.back(who(world))
    thanks = opens(world, "commerce:thanks")
    assert has_element?(thanks, "[data-role=commerce-order-number]")
    assert has_element?(thanks, "[data-role=commerce-order-lines]")
    stranger = opens(browser(world, :another), "commerce:thanks")
    refute has_element?(stranger, "[data-role=commerce-order-number]")
  end

  test "who reads prices in another currency is told which one is charged" do
    world = shop() |> person(:keeper, ["admin:dashboard:commerce:storefront"])
    {:ok, _euro} = MishkaCommerce.show_currency(%{code: "EUR", rate: "0.92"}, as(world))
    world = world |> person(:visitor) |> adds(:mug)

    refute has_element?(opens(world, "commerce:cart"), "[data-role=commerce-charged]")
    view = opens(world, "commerce:cart", %{"currency" => "EUR"})
    assert text(view, "[data-role=commerce-charged]") == "You pay in USD"
    assert text(view, "[data-role=commerce-total]") == "$28.00"
  end

  test "an Arabic page says each press in Arabic, also what is said by the work behind the button" do
    world = shop(currency: "JPY", languages: ["ar", "en"]) |> adds(:mug)
    translated(world, "ar", "Your cart is up to date", "سلتك محدثة")
    translated(world, "ar", "Look at what is marked, then press once more.", "انظر إلى المعلَّم")
    translated(world, "ar", "ZIP code", "الرمز البريدي")

    cart = opens(world, "commerce:cart", %{}, language: "ar")
    cart |> element("[data-role=commerce-cart-line] button", "+") |> render_click()
    assert text(cart, "[data-role=commerce-cart] [role=status]") == "سلتك محدثة"
    refute text(cart, "[data-role=commerce-total]") =~ ".00"

    view = opens(world, "commerce:checkout", %{}, language: "ar")
    view |> element("[data-role=commerce-checkout-pay] form") |> render_submit()
    at_rest(view)
    assert text(view, "[data-role=commerce-told]") =~ "انظر إلى المعلَّم"
    assert text(view, "[data-role=commerce-checkout-address]") =~ "الرمز البريدي"
  end

  test "a press nobody drew changes nothing and breaks nothing" do
    world = shop() |> adds(:mug)
    view = opens(world, "commerce:cart")
    line = element(view, "[data-role=commerce-cart-line] button", "+")

    for forged <- [
          %{"variant_id" => "x", "quantity" => "1"},
          %{"variant_id" => %{"a" => 1}, "quantity" => []},
          %{"price" => "0", "quantity" => "-5"}
        ],
        do: render_click(line, forged)

    pay = opens(world, "commerce:checkout")

    for {press, typed} <- [
          {"write", %{"place" => "x", "email" => %{"a" => 1}, "phone" => []}},
          {"write", %{"place" => %{"city" => %{"a" => 1}, "country" => "ZZ"}}},
          {"deliver", %{"delivery" => %{"a" => 1}}},
          {"code", %{"code" => %{"a" => 1}}},
          {"add", %{"variant_id" => "x", "quantity" => "many"}},
          {"no_such_press", %{}}
        ],
        do:
          pay
          |> with_target("[data-phx-component]:has(#commerce-contact-form)")
          |> render_click(press, typed)

    assert %{total: "$28.00", lines: [%{quantity: 1}]} = cart(world)
  end

  test "a checkout with nothing in the cart says so, and leads back to the shop" do
    view = opens(shop(), "commerce:checkout")
    assert has_element?(view, "[data-role=commerce-checkout-empty] a[href='/shop']")
    refute has_element?(view, "form")
  end

  test "the check of the site names a block of buying that a seller took off" do
    site_id = site_id(shop())
    assert Pages.incomplete(site_id) == []

    %{page: page} = site_id |> Pages.all() |> Enum.find(&(&1.record == "commerce:checkout"))
    bare = String.replace(page.template, "commerce-checkout-delivery", "commerce-search-box")
    Ash.Seed.update!(page, %{template: bare})

    assert [%{title: "Checkout", blocks: ["commerce-checkout-delivery"]}] =
             Pages.incomplete(site_id)
  end

  test "a page without its button is offered ours as a draft, once, and visitors keep the seller's" do
    world = shop()
    site_id = site_id(world)
    owner = person(person(world, :owner))
    assert [] = Needs.lines(owner) |> Enum.reject(&(&1.count == 0))

    %{page: page} = site_id |> Pages.all() |> Enum.find(&(&1.record == "commerce:shop"))
    Ash.Seed.update!(page, %{template: "<h1>Mine</h1>"})
    assert [%{record: "commerce:shop"}] = Pages.incomplete(site_id)
    assert [%{count: 1, detail: detail, link: "/admin" <> _}] = Needs.lines(owner)
    assert detail =~ "the button that puts something in the cart"
    refute detail =~ "commerce-buy-button"

    %{checks: checks} = Doctor.call(%{app: :mishka_commerce, checks: []}) |> elem(1)
    check = Enum.find(checks, &(&1.id == "shop_buying"))
    assert {:problems, [%{repair: "" <> _} = problem]} = check.run.(site_id, owner)
    assert {:ok, _said} = check.repair.run.(site_id, owner, problem)
    assert {:ok, :waiting} = Pages.draft(owner, site_id, "commerce:shop")

    assert %{page: %{template: "<h1>Mine</h1>"}} =
             site_id |> Pages.all() |> Enum.find(&(&1.record == "commerce:shop"))

    assert [%{template: draft}] =
             PageDraft
             |> Ash.Query.filter(site_id == ^site_id)
             |> Ash.read!(tenant: site_id, authorize?: false)

    assert draft =~ "commerce-buy-button"

    packer = person(person(world, :packer))
    assert {:error, _forbidden} = Pages.draft(packer, site_id, "commerce:shop")
  end

  test "cash to the courier becomes cash at the counter with a pickup, and the page says so" do
    world =
      shop()
      |> connected("offline", mode: :live)
      |> pickup(:studio, name: "The studio")
      |> adds(:mug)
      |> writes()

    view = opens(world, "commerce:checkout")
    way = fn key -> "[data-role=commerce-checkout-pay] input[name=way][value='#{key}']" end

    view
    |> element("#commerce-pay-form")
    |> render_change(%{"way" => "offline:cash_on_delivery"})

    at_rest(view)
    assert has_element?(view, way.("offline:cash_on_delivery") <> "[checked]")
    refute has_element?(view, "[data-role=commerce-way-changed]")

    picked = Enum.find(cart(world, :checkout).ways, &(&1.name == "Pick up at The studio"))

    view
    |> element("[data-role=commerce-checkout-delivery] form")
    |> render_change(%{"delivery" => picked.key})

    at_rest(view)
    assert has_element?(view, way.("offline:pay_at_pickup") <> "[checked]")
    told = text(view, "[data-role=commerce-way-changed]")
    assert told =~ "Cash on delivery" and told =~ "Pay at pickup"

    view |> element("#commerce-pay-form") |> render_change(%{"way" => "stripe:card"})
    at_rest(view)
    refute has_element?(view, "[data-role=commerce-way-changed]")
  end

  test "a text of ours turns in its own direction, wherever a block writes it" do
    %{"components" => components} = Kit.bundle_path() |> File.read!() |> JSON.decode!()

    for %{"name" => name, "template" => template} <- components do
      assert Regex.scan(~r/<(?!bdi|option)[^<]*>\s*\{t\([^}]*\}/, template) == [], name
    end
  end

  test "a press to pay with something missing says it at the button, and the fields are marked" do
    world = shop() |> adds(:mug)
    view = opens(world, "commerce:checkout")
    view |> element("[data-role=commerce-checkout-pay] form") |> render_submit()
    at_rest(view)
    assert has_element?(view, "[data-role=commerce-checkout-pay] [role=alert]")
    assert has_element?(view, "[data-role=commerce-checkout-contact] input[aria-invalid=true]")
    assert has_element?(view, "[data-role=commerce-checkout-address] input[aria-invalid=true]")
  end

  test "each field has a name a screen reader says, and what a page asks is written once" do
    world = shop() |> adds(:mug)

    for record <- ["commerce:cart", "commerce:checkout"] do
      page = world |> opens(record) |> render() |> LazyHTML.from_fragment()
      ids = page |> LazyHTML.query("[id]") |> LazyHTML.attribute("id")
      assert ids == Enum.uniq(ids)
      assert Enum.count(LazyHTML.query(page, "h1")) == 1
      fields = LazyHTML.query(page, "input:not([type=hidden]), select, textarea")

      labelled =
        LazyHTML.query(page, "label input:not([type=hidden]), label select, label textarea")

      assert Enum.count(fields) == Enum.count(labelled)
      refute LazyHTML.to_html(page) =~ key(world) |> MishkaCmsCore.Runtime.VisitorKey.hash()
    end
  end
end
