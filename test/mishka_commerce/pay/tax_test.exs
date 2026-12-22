# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.TaxTest.Broken do
  use MishkaCommerce.Plugin.TaxService,
    key: "broken_tax",
    label: "Broken tax",
    summary: "Fails whatever it is asked.",
    priority: 1

  @impl true
  def state(_site_id), do: raise("broken")

  @impl true
  def calculate(_request), do: raise("broken")

  @impl true
  def record(_answer, _reference), do: raise("broken")
end

defmodule MishkaCommerce.Pay.TaxTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Pay

  alias MishkaCommerce.{Events, Money, Pay}
  alias MishkaCommerce.Pay.{Tax, TaxAnswer, TaxRegistration}

  @cart "0193e1a0-0000-7000-8000-000000000001"

  defp usd(minor), do: Money.new(minor, "USD") |> elem(1)

  defp cart(more) do
    Map.merge(
      %{
        cart_id: @cart,
        currency: "USD",
        address: %{country: "US", postal_code: "10001", state: "NY"},
        lines: [
          %{reference: "a", amount: usd(2000), quantity: 1},
          %{reference: "b", amount: usd(1000), quantity: 2}
        ],
        delivery: usd(500)
      },
      more
    )
  end

  defp count(world, more \\ %{}, last \\ nil), do: Tax.calculate(site_id(world), cart(more), last)

  defp sale(currency, key_set), do: %{cart_id: @cart, currency: currency, key_set: key_set}

  defp ready, do: world() |> store(:kiln) |> connected() |> bank()

  describe "with a tax service" do
    test "each line has its tax, and the delivery its own" do
      assert {:ok, %TaxAnswer{tax_minor: 350, delivery_minor: 50, in_prices: true} = answer} =
               count(ready())

      assert {200, 100} = {TaxAnswer.of_line(answer, "a"), TaxAnswer.of_line(answer, "b")}
      assert TaxAnswer.of_line(answer, "c") == 0
      assert answer.key_set == :test

      assert_received {:asked, "POST", _path, _key,
                       %{"line_items[0][tax_behavior]" => "inclusive"}}
    end

    test "prices without tax and a delivery that is not taxed are asked so" do
      world =
        ready()
        |> setting("commerce.tax.in_prices", false)
        |> setting("commerce.tax.on_delivery", false)

      assert {:ok, %{tax_minor: 300, delivery_minor: 0, in_prices: false}} = count(world)
      assert_received {:asked, "POST", _path, _key, params}
      assert params["line_items[0][tax_behavior]"] == "exclusive"
      refute params["shipping_cost[amount]"]
    end

    test "the same cart is asked once, and another one again" do
      world = ready()
      assert {:ok, first} = count(world)
      assert_received {:asked, "POST", _path, _key, _params}

      assert count(world, %{}, first) == {:ok, first}
      refute_received {:asked, "POST", _path, _key, _params}

      assert {:ok, %{hash: hash}} = count(world, %{delivery: nil}, first)
      refute hash == first.hash
      assert_received {:asked, "POST", _path, _key, _params}

      old = %{first | expires_at: DateTime.add(DateTime.utc_now(), -1)}
      assert {:ok, _again} = count(world, %{}, old)
      assert_received {:asked, "POST", _path, _key, _params}
    end

    test "a buyer marked \"no tax\" pays none while the store says so" do
      world = ready()
      assert {:ok, %{free: true, tax_minor: 0, service: nil}} = count(world, %{no_tax: true})
      refute_received {:asked, "POST", _path, _key, _params}

      world = setting(world, "commerce.tax.free_for_marked", false)
      assert {:ok, %{free: false, tax_minor: 350}} = count(world, %{no_tax: true})
    end

    test "an exemption that is withdrawn, or given, is seen at the next ask" do
      world = ready()
      soon = DateTime.add(DateTime.utc_now(), 3600)
      assert {:ok, %{free: true, expires_at: until} = free} = count(world, %{no_tax: true})
      assert DateTime.before?(until, soon)
      id = site_id(world)
      assert Tax.holds?(free, id, sale("USD", :live))

      # The buyer is no longer marked.
      assert {:ok, %{free: false, tax_minor: 350} = taxed} = count(world, %{}, free)
      # Marked again: the kept answer that was taxed is not used.
      assert {:ok, %{free: true, tax_minor: 0}} = count(world, %{no_tax: true}, taxed)

      # The store stopped to free anybody.
      world = setting(world, "commerce.tax.free_for_marked", false)
      refute Tax.holds?(free, id, sale("USD", :live))
      assert {:ok, %{free: false, tax_minor: 350}} = count(world, %{no_tax: true}, free)
    end

    test "an answer is of one store, one currency and one set of keys, for an hour at most" do
      world = ready() |> store(:matcha) |> connected()
      other = site_id(world)
      world = store(world, :kiln)
      id = site_id(world)
      assert {:ok, answer} = count(world)

      assert DateTime.diff(answer.expires_at, DateTime.utc_now()) <= 3600
      assert Tax.holds?(answer, id, sale("USD", :test))
      refute Tax.holds?(answer, id, sale("USD", :live))
      refute Tax.holds?(answer, id, sale("EUR", :test))
      refute Tax.holds?(answer, other, sale("USD", :test))
      refute Tax.holds?(%{answer | site_id: other}, other, sale("USD", :test))
      refute Tax.holds?(%{answer | expires_at: nil}, id, sale("USD", :test))

      refute Tax.holds?(answer, id, %{sale("USD", :test) | cart_id: Ecto.UUID.generate()})
      assert {:ok, %{cart_id: moved}} = count(world, %{cart_id: Ecto.UUID.generate()}, answer)
      refute moved == @cart

      assert {:ok, %{site_id: ^other, ref: ref}} = world |> store(:matcha) |> count(%{}, answer)
      refute ref == answer.ref

      MishkaCommerce.set_provider_mode!(connection(world), :live, tenant: id, authorize?: false)
      refute Tax.holds?(answer, id, sale("USD", :test))
      assert {:ok, %{key_set: :live}} = count(world, %{}, answer)
    end

    test "a new place to collect in makes a kept answer old" do
      world = ready() |> person(:owner)
      assert {:ok, answer} = count(world)
      MishkaCommerce.collect_tax!(%{country: "DE"}, as(world))
      refute Tax.holds?(answer, site_id(world), sale("USD", :test))
      assert {:ok, %{ref: ref}} = count(world, %{}, answer)
      refute ref == answer.ref
    end

    test "a checkout takes only a tax that holds, and says none only where none is collected" do
      world = ready()
      again = "The tax of this cart has to be worked out again."
      assert {:ok, answer} = count(world)

      pay = fn world, tax ->
        Pay.checkout(site_id(world), %{
          way: "stripe:card",
          cart_id: @cart,
          cart_version: "v1",
          snapshot: bought(4500, "USD", %{tax: tax || answer}),
          attempt: System.unique_integer([:positive, :monotonic]),
          total: usd(4500),
          tax: tax,
          success_url: "https://shop.test/a",
          cancel_url: "https://shop.test/b"
        })
      end

      assert {:ok, %{checkout: checkout}} = pay.(world, answer)
      world |> act("says no tax", &pay.(&1, nil)) |> assert_refused(again)

      world
      |> act("takes another cart's tax", &pay.(&1, %{answer | cart_id: Ecto.UUID.generate()}))
      |> assert_refused(again)

      assert {:error, _not_settled} = Tax.record(answer, checkout)
      settled = %{checkout | state: :settled, order_id: Ecto.UUID.generate()}
      assert :ok = Tax.record(answer, settled)
      assert {:error, _live} = Tax.record(answer, %{settled | key_set: :live})
      assert {:error, _store} = Tax.record(answer, %{settled | site_id: Ecto.UUID.generate()})

      MishkaCommerce.set_provider_mode!(connection(world), :live,
        tenant: site_id(world),
        authorize?: false
      )

      world |> act("pays live with a test tax", &pay.(&1, answer)) |> assert_refused(again)
    end

    test "one that is on but broken sells nothing, and is never taken for none" do
      world = ready() |> plug_in(__MODULE__.Broken)
      id = site_id(world)
      buyer = "The tax of your order cannot be worked out right now. Try again in a few minutes."

      ExUnit.CaptureLog.capture_log(fn ->
        assert {:broken, seller} = Tax.service(id)
        assert seller =~ "Broken tax"
        assert seller =~ "is on but does not work"
        assert {:error, ^buyer} = count(world)

        asked = %{
          way: "stripe:card",
          cart_id: @cart,
          cart_version: "v1",
          snapshot: bought(4500),
          attempt: 1,
          total: usd(4500),
          tax: nil,
          success_url: "https://shop.test/a",
          cancel_url: "https://shop.test/b"
        }

        assert {:error, ^buyer} = Pay.checkout(id, asked)
        refute_received {:asked, "POST", "/v1/checkout/sessions", _key, _params}

        # Turned off, it is no service: the next one counts.
        world = switch(world, "broken_tax", false)
        assert {:ok, %{service: "provider_tax"}} = count(world)
      end)
    end

    test "one that is down is an error and never no tax" do
      world = ready()
      MishkaPay.Test.stub_http(&Plug.Conn.send_resp(&1, 500, "down"))
      assert {:error, sentence} = count(world)
      assert sentence =~ "Try again"
    end
  end

  describe "with none" do
    test "each reason is a sentence of its own" do
      world = world() |> store(:kiln)
      assert {:off, "Connect a payment provider that has a tax service first."} = count(world)

      assert {:off, "\u2068PayPal\u2069 has no tax service."} =
               world |> connected("paypal") |> count()

      assert {:off, "Connect a payment provider" <> _} =
               world |> store(:matcha) |> count()
    end

    test "a store that turned the service off collects none" do
      assert {:off, "No tax service is on" <> _} =
               ready() |> switch("provider_tax", false) |> count()
    end
  end

  describe "a plugin" do
    test "changes the lines before they are counted" do
      world =
        ready()
        |> answer(Events.tax_before_calculate(), fn payload ->
          {:ok, %{payload | lines: Enum.take(payload.lines, 1)}}
        end)

      assert {:ok, %{lines: lines}} = count(world)
      assert [%{reference: "a"}] = lines
    end

    test "refuses, or fails, and the sale waits" do
      world = ready()

      world
      |> answer(Events.tax_before_calculate(), fn _payload -> {:refuse, "Not there."} end)
      |> then(&assert count(&1) == {:error, "Not there."})

      ExUnit.CaptureLog.capture_log(fn ->
        world
        |> answer(Events.tax_before_calculate(), fn _payload -> raise "broken" end)
        |> then(&assert {:error, _sentence} = count(&1))
      end)
    end

    test "that answers lines nobody can count stops the sale" do
      world = ready()

      for wrong <- [:none, [%{reference: "a"}], [%{reference: "a", amount: -1, quantity: 1}]] do
        world
        |> answer(Events.tax_before_calculate(), fn payload ->
          {:ok, %{payload | lines: wrong}}
        end)
        |> then(&assert {:error, "The tax of this cart" <> _} = count(&1))
      end
    end
  end

  describe "a place" do
    defp collect(world, attrs), do: MishkaCommerce.collect_tax(attrs, as(world))

    test "is registered at the service first, once, and stopped there too" do
      world = ready() |> person(:owner)

      world =
        world
        |> act("collects in Germany", &collect(&1, %{country: "DE", tax_number: "DE 12.3/4"}),
          keep: :place
        )
        |> assert_ok()
        |> tap(fn _world ->
          assert_received {:asked, "POST", "/v1/tax/registrations", _key, %{"country" => "DE"}}
        end)
        |> act("collects there again", &collect(&1, %{country: "DE"}))
        |> assert_refused("The store collects tax there already.")

      refute_received {:asked, "POST", "/v1/tax/registrations", _key, _params}

      assert %{
               state: :collecting,
               key_set: :test,
               provider: "stripe",
               provider_ref: "taxreg_" <> _
             } =
               thing(world, :place)

      world
      |> act("stops", &MishkaCommerce.stop_collecting_tax(thing(&1, :place), as(&1)))
      |> assert_ok()
      |> act("collects there later", &collect(&1, %{country: "DE"}))
      |> assert_ok()
    end

    test "is not written when the service refuses" do
      world = ready() |> person(:owner)
      MishkaPay.Test.stub_http(&Plug.Conn.send_resp(&1, 500, "down"))
      world |> act("collects", &collect(&1, %{country: "DE"})) |> assert_refused()
      assert Ash.read!(TaxRegistration, as(world)) == []
    end

    test "needs a service, a country and a number that is one" do
      world()
      |> store(:kiln)
      |> connected("paypal")
      |> person(:owner)
      |> act("collects", &collect(&1, %{country: "DE"}))
      |> assert_refused("PayPal has no tax service.")
      |> act("types a sentence", &collect(&1, %{country: "Germany"}))
      |> assert_refused()
      |> act("types signs", &collect(&1, %{country: "DE", tax_number: "<b>1</b>"}))
      |> assert_refused("A tax number has only letters, numbers, spaces, dots and slashes.")

      ready()
      |> person(:packer)
      |> act("collects", &collect(&1, %{country: "DE"}))
      |> assert_forbidden()
    end
  end
end
