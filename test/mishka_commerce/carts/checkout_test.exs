# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.CheckoutTest do
  @moduledoc """
  From the cart to an order, through the door every block and endpoint asks. The provider is `MishkaCommerce.Test.Provider`, and the orders are
  written by the shop itself.
  """

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Carts, Catalogue, Delivery}
  import MishkaCommerce.Test.Stock, except: [shop: 1]
  import MishkaCommerce.Test.Offers, only: [discount: 3]
  import MishkaCommerce.Test.Pay, only: [by_hand?: 0, connected: 3]

  alias MishkaCommerce.Carts
  alias MishkaCommerce.Carts.{Paying, Thanks}
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Pay.Checkout
  alias MishkaCommerce.Stock.Hold
  alias MishkaCommerce.Test.Kinds.Voucher
  alias MishkaCommerce.Test.{Orders, Provider}

  @card "stripe:card"

  defp shop(facts \\ []) do
    {asked, facts} = Keyword.split(facts, [:post, :to])

    world()
    |> store(:plain, [home_country: "US"] ++ facts)
    |> live(:mug, price: "28.00")
    |> plug_in(Voucher)
    |> live(:guide, price: "9.00", kind: "voucher", kind_data: %{"valid_months" => 6})
    |> stocked(:mug, 5)
    |> zone(:home, [asked[:to] || "US"])
    |> rate(:post, :home, name: "Post", price: asked[:post] || "6")
    |> connected("stripe", mode: :live)
    |> switch("provider_tax", false)
    |> Orders.real()
    |> pages_of_the_shop()
    |> browser(:phone)
    |> thing(:provider, Provider.start())
  end

  defp taxed(address) do
    shop()
    |> plug_in(MyShop.FixedTax)
    |> switch("my_shop.fixed_tax", true)
    |> pickup(:studio, name: "The studio", address: address)
    |> adds(:mug)
    |> writes()
    |> takes("Pick up at The studio")
  end

  defp all(world, resource, more \\ []),
    do: Ash.read!(resource, [tenant: site_id(world), authorize?: false] ++ more)

  defp page_of(world) do
    [%{checkout_id: id}] = world |> all(Checkout) |> Enum.filter(&(&1.state == :open))
    id
  end

  defp leaves(%{last: {:leave, "https://" <> _page}}), do: true
  defp leaves(%{last: {:go, address}}), do: flunk("It went to #{address}")

  defp leaves(%{last: {:stay, %{said: said, wrong: wrong, lines: lines}}}),
    do: flunk("#{said} #{inspect(wrong)} #{inspect(Enum.map(lines, & &1.trouble))}")

  defp thanks(world), do: Thanks.of(who(world), who(world).visitor)

  describe "what the page asks for" do
    test "a parcel needs an address with the fields of its country, and what was typed stays" do
      world = shop() |> adds(:mug)

      assert %{form: %{kind: :parcel, fields: fields}} = shown = cart(world, :checkout)
      assert Enum.map(shown.ways, & &1.name) == ["Post"]

      assert "ZIP code" in Enum.map(fields, & &1.label)

      world = writes(world, %{"phone" => "+1 503 555 0100", "place" => %{"line2" => "2nd floor"}})
      assert world.last.wrong == %{}
      assert %{form: %{email: "mara@example.com", place: place}} = cart(world, :checkout)
      assert %{country: "US", city: "Portland", line2: "2nd floor", postcode: "97214"} = place

      japan = writes(world, %{"place" => %{"country" => "JP"}})
      labels = Enum.map(japan.last.form.fields, & &1.label)
      assert "Prefecture" in labels and "Postcode" in labels
      assert %{city: "Portland"} = japan.last.form.place
    end

    test "a digital thing asks for no address and no delivery" do
      world = shop() |> adds(:guide)
      assert %{form: %{kind: :none}, ways: [], total: "$9.00"} = cart(world, :checkout)
    end

    test "what is wrong is said at its field, in words" do
      world =
        shop() |> adds(:mug) |> writes(%{"email" => "mara", "place" => %{"postcode" => "9"}})

      assert %{wrong: %{email: email, postcode: postcode}} = world.last
      assert email =~ "name@example.com" and postcode =~ "Check this"

      assert {:stay, shown} = pays(world, @card).last
      assert %{tone: :bad, all: true, said: "Look at what is marked" <> _} = shown
      assert all(world, Checkout) == []
    end

    test "a pickup asks who comes, and the order has that name" do
      world = shop() |> pickup(:studio, name: "The studio") |> adds(:mug)

      world =
        world |> writes(%{"place" => %{"name" => ""}}) |> takes("Pick up at The studio")

      assert %{form: %{kind: :pickup, countries: [], fields: fields}} = cart(world, :checkout)
      assert Enum.map(fields, & &1.name) == [:name]
      assert {:stay, %{wrong: %{name: _needed} = wrong}} = pays(world, @card).last
      assert map_size(wrong) == 1
      named = writes(world, %{"place" => %{"name" => "Ana Ruiz"}})
      assert leaves(pays(named, @card))
      assert [%{snapshot: %{"customer_name" => "Ana Ruiz"}}] = all(named, Checkout)
    end

    test "a pickup place needs no address" do
      world = shop() |> pickup(:studio, name: "The studio") |> adds(:mug)
      world = world |> writes() |> takes("Pick up at The studio")
      assert %{total: "$28.00", ways: ways} = world.last

      assert %{picked: true, price: "Free"} =
               Enum.find(ways, &(&1.name == "Pick up at The studio"))

      assert world.last.delivery_free_from == nil
      assert leaves(pays(world, @card))
    end

    test "the tax of a pickup is counted from the postcode in the address of its place" do
      world = taxed("1420 SE Alder Street, Portland, OR 97214")

      assert %{form: %{kind: :pickup}, total: "$28.00", total_later: false} =
               cart(world, :checkout)

      assert leaves(pays(world, @card))
    end

    test "a pickup place that names no postcode asks the buyer for theirs, and nobody is stuck" do
      world = taxed("14 Alder Street, Portland")
      assert %{form: %{kind: :pickup_tax, fields: fields}} = cart(world, :checkout)
      assert Enum.map(fields, & &1.name) == [:name, :postcode]
      assert %{total: "$28.00"} = cart(world, :checkout)
      nowhere = writes(world, %{"place" => %{"postcode" => ""}})
      assert {:stay, %{wrong: %{postcode: _needed}}} = pays(nowhere, @card).last
      assert leaves(world |> writes() |> pays(@card))
    end

    test "terms the store asks for have to be ticked" do
      world = shop() |> setting("commerce.checkout.terms", true) |> adds(:mug) |> writes()
      assert {:stay, %{wrong: %{terms: _}}} = pays(world, @card).last

      assert leaves(world |> writes(%{"terms" => "true"}) |> pays(@card))
    end

    test "a store that sells to accounts alone sends a guest to sign in" do
      world = shop() |> setting("commerce.checkout.guest", false) |> adds(:mug) |> writes()
      assert {:stay, %{said: "Sign in to pay." <> _}} = pays(world, @card).last

      assert leaves(world |> signs_in_here(:mara) |> writes() |> pays(@card))
    end
  end

  describe "the sum" do
    test "it is the goods, the delivery and what is off, and the page of the provider asks for that very one" do
      world = shop() |> discount(:tenth, percent: 10) |> adds(:mug, 2) |> writes()
      provider = thing(world, :provider)
      world = codes(world, thing(world, :tenth).code)
      assert %{total: "$56.40", pay_label: "Pay $56.40"} = cart(world, :checkout)

      assert leaves(pays(world, @card))
      assert Provider.now(provider).pages[page_of(world)].amount == 5640
    end

    test "another one than the buyer saw stops the press and is shown, and the next press goes on" do
      world = shop() |> adds(:mug) |> writes()
      seen = cart(world, :checkout).seen
      dearer = money_of(world, "31.00")
      Ash.Seed.update!(variant(world, :mug), %{price: dearer}, tenant: site_id(world))

      assert {:stay, %{said: "The total is another one now." <> _, total: "$37.00"}} =
               pays(world, @card, seen: seen).last

      assert all(world, Checkout) == [] and all(world, Hold) == []
      assert leaves(pays(world, @card))
    end

    test "in a currency without decimals" do
      world = shop(currency: "JPY", languages: ["ja", "en"], post: "700") |> adds(:mug)
      assert %{total: total} = writes(world).last
      assert total =~ ~r/[¥￥]/u
      refute total =~ "."
    end
  end

  describe "once" do
    test "pressed twice, and in two tabs at the same moment, it is one try, one page and one hold" do
      world = shop() |> adds(:mug, 2) |> writes()
      provider = thing(world, :provider)
      seen = cart(world, :checkout).seen

      pages =
        [1, 2, 3]
        |> Task.async_stream(fn _tab -> pays(world, @card, seen: seen).last end)
        |> Enum.map(fn {:ok, answer} -> answer end)

      assert [{:leave, page}] = pages |> Enum.filter(&match?({:leave, _}, &1)) |> Enum.uniq()
      assert {:leave, ^page} = pays(world, @card, seen: seen).last

      assert [{kept, _open}] =
               Enum.reject(Provider.now(provider).pages, &match?({_, %{status: "expired"}}, &1))

      assert page =~ kept
      assert [%{state: :open}] = all(world, Checkout)
      assert_stock(world, :mug, held: 2)
    end

    test "the message, twice, and the way back make one order, and the thanks are this browser's alone" do
      world = shop() |> adds(:mug, 2) |> writes()
      provider = thing(world, :provider)
      world = pays(world, @card)
      payment = Provider.pay(provider, page_of(world))

      Provider.tell(world, provider, payment)
      assert "/shop/checkout/thanks" = Paying.back(who(world))
      Provider.tell(world, provider, payment)

      assert [%{number: number, email: email}] = all(world, Order)
      assert to_string(email) == "mara@example.com"
      assert %{state: :placed, number: ^number, order: %{lines: [_mug]}} = thanks(world)
      assert cart(world).empty
      assert_stock(world, :mug, on_shelf: 5, to_sell: 3)
      assert %{state: :elsewhere, number: nil, order: nil} = thanks(browser(world, :another))
    end

    test "back before the message, the order is there already" do
      world = shop() |> adds(:mug) |> writes()
      provider = thing(world, :provider)
      world = pays(world, @card)
      Provider.pay(provider, page_of(world))
      assert "/shop/checkout/thanks" = Paying.back(who(world))
      assert [_one] = all(world, Order)
    end

    test "back with nothing paid it is the checkout again, with everything still there" do
      world = shop() |> adds(:mug) |> writes()
      world = pays(world, @card)
      assert "/shop/checkout" = Paying.back(who(world))
      assert %{units: 1, form: %{email: "mara@example.com"}} = cart(world, :checkout)
      assert %{state: :elsewhere} = thanks(world)
    end

    test "who turns back gives the units back, and may pay again" do
      world = shop() |> adds(:mug) |> writes()
      world = pays(world, @card)
      assert_stock(world, :mug, held: 1)
      assert "/shop/checkout" = Paying.left(who(world))
      assert_stock(world, :mug, held: 0)
      assert leaves(pays(world, @card))
      assert_stock(world, :mug, held: 1)
    end

    test "a cart changed after the page was opened ends that page, and the next press opens another" do
      world = shop() |> adds(:mug) |> writes()
      provider = thing(world, :provider)
      world = pays(world, @card)
      first = page_of(world)
      world = world |> sets(:mug, 2) |> pays(@card)
      assert leaves(world)
      assert Provider.pay(provider, first) == nil
      assert Provider.now(provider).pages[page_of(world)].amount == 6200
      assert_stock(world, :mug, held: 2)
    end

    test "the last one goes to who pays first, and the other reads why" do
      world = shop() |> adds(:mug, 5) |> writes()
      other = world |> browser(:another) |> adds(:mug, 1) |> writes()
      assert leaves(world |> browser(:phone) |> pays(@card))
      assert {:stay, %{tone: :bad, lines: [%{trouble: "" <> _}]}} = pays(other, @card).last
      assert [_one] = all(world, Checkout)
    end

    test "a provider that does not answer leaves the cart as it was, and the same press works later" do
      world = shop() |> adds(:mug) |> writes()
      provider = thing(world, :provider)
      Provider.set(provider, down: true)
      assert {:stay, %{tone: :bad, said: "" <> _, units: 1}} = pays(world, @card).last
      Provider.set(provider, down: false)
      assert leaves(pays(world, @card))
      assert_stock(world, :mug, held: 1)
    end
  end

  test "what costs nothing is ordered with one press and no provider" do
    world = shop() |> discount(:gift, percent: 100) |> adds(:guide) |> writes()
    world = codes(world, thing(world, :gift).code)
    assert %{pay_label: "Place the order", pay_ways: []} = cart(world, :checkout)
    assert {:go, "/shop/checkout/thanks"} = pays(world, nil).last
    assert [%{total: total}] = all(world, Order)
    assert Money.zero?(total)
    assert %{state: :placed} = thanks(world)
  end

  if by_hand?() do
    test "the courier takes money at the door alone, and the counter from who comes to it" do
      world =
        shop() |> connected("offline", mode: :live) |> pickup(:studio, name: "The studio")

      world = world |> adds(:mug) |> writes()
      hands = &for(%{key: "offline:" <> way} <- &1.pay_ways, do: way)
      assert hands.(cart(world, :checkout)) == ["cash_on_delivery", "bank_transfer"]
      world = takes(world, "Pick up at The studio")
      assert hands.(world.last) == ["bank_transfer", "pay_at_pickup"]
      assert {:stay, %{tone: :bad}} = pays(world, "offline:cash_on_delivery").last

      file = world |> browser(:tablet) |> adds(:guide)
      assert hands.(cart(file, :checkout)) == ["bank_transfer"]
    end

    test "a payment by hand makes the order at once, and the thanks say how to pay" do
      world = shop() |> connected("offline", mode: :live) |> adds(:mug) |> writes()
      [way | _more] = for %{key: "offline" <> _ = key} <- cart(world, :checkout).pay_ways, do: key
      world = pays(world, way)
      if match?({:stay, _}, world.last), do: leaves(world)
      assert {:go, "/shop/checkout/thanks"} = world.last
      assert [%{payment_state: _waits}] = all(world, Order)
      assert %{number: "" <> _, order: %{rows: rows}} = thanks(world)
      assert "Pay the courier in cash when your parcel arrives." in Enum.map(rows, & &1.value)
    end
  end

  test "the thanks show a line as the cart did, with the discount on a line of its own" do
    world = shop() |> connected("offline", mode: :live)
    world = world |> discount(:ten, percent: 10) |> adds(:mug, 2)
    world = world |> codes(thing(world, :ten).code) |> writes()
    assert %{lines: [%{total: "$56.00"}]} = cart(world, :checkout)
    [way | _more] = for %{key: "offline" <> _ = key} <- cart(world, :checkout).pay_ways, do: key
    assert {:go, _thanks} = pays(world, way).last

    assert %{order: %{lines: [%{amount: "$56.00"}], rows: rows}} = thanks(world)
    assert Enum.any?(rows, &(&1.value == "−$5.60"))
  end

  test "an account's order is its customer's, and the yes to news is kept with its words" do
    world = shop() |> signs_in_here(:mara) |> adds(:mug)
    provider = thing(world, :provider)
    world = world |> writes(%{"newsletter" => "true"}) |> pays(@card)
    payment = Provider.pay(provider, page_of(world))
    world = world |> hear("commerce:checkout:paid") |> Provider.tell(provider, payment)
    assert "/shop/checkout/thanks" = Paying.back(who(world))

    assert [%{customer_id: "" <> id}] = all(world, Order)
    assert %{id: ^id} = Carts.Who.known(who(world)).customer
    world = listen(world)
    assert_told(world, "commerce:checkout:paid", &(&1.order.customer_id == id))
    customer = MishkaCommerce.get_customer!(id, tenant: site_id(world), authorize?: false)
    assert MishkaCommerce.Buyers.agreed?(customer, :email)
  end

  describe "a plugin" do
    test "refuses a checkout with its sentence" do
      world = shop() |> adds(:mug) |> writes()

      answer(world, "commerce:checkout:before_start", fn _asked ->
        {:refuse, "Not on Sundays."}
      end)

      assert {:stay, %{said: "Not on Sundays."}} = pays(world, @card).last
      assert all(world, Hold) == []
    end

    test "changes the price of a line, or keeps it from being bought" do
      world = shop()

      answer(world, "commerce:cart:before_add", fn asked ->
        if asked.quantity > 2,
          do: {:refuse, "Two for each buyer."},
          else: {:ok, %{asked | unit_price: Money.new(:USD, "20.00")}}
      end)

      world = adds(world, :mug, 2)
      assert %{total: "$40.00"} = cart(world)
      assert %{tone: :bad, said: "Two for each buyer."} = adds(world, :mug).last
    end
  end

  test "nothing a buyer typed is in the log or in the news of the shop" do
    world = shop() |> adds(:mug)
    MishkaCommerce.Test.watch_telemetry([[:mishka_cms, :commerce_carts, :press]], site_id(world))

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        world |> writes(%{"note" => "Ring twice"}) |> pays(@card)
      end)

    for private <- ["mara@example.com", "Lindqvist", "Pottery Lane", "Ring twice"],
        do: refute(log =~ private)

    assert_received {:telemetry, [:mishka_cms, :commerce_carts, :press], %{count: 1}, told}
    assert told |> Map.keys() |> Enum.sort() == [:outcome, :press, :site_id]
  end

  test "the queries of the checkout do not grow with the lines" do
    world = shop() |> adds(:mug) |> writes()
    {_shown, few} = MishkaCommerce.Test.queries(fn -> cart(world, :checkout) end)

    world =
      for number <- 1..8, reduce: world do
        world ->
          name = :"thing#{number}"
          world |> live(name, price: "3") |> stocked(name, 9) |> adds(name)
      end

    {_shown, many} = MishkaCommerce.Test.queries(fn -> cart(world, :checkout) end)
    assert many == few
  end
end
