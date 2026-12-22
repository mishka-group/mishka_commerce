# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.TaxTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Pay

  alias MishkaCommerce.{Events, Money}
  alias MishkaCommerce.Pay.{Tax, TaxAnswer, TaxRegistration}

  defp usd(minor), do: Money.new(minor, "USD") |> elem(1)

  defp cart(more) do
    Map.merge(
      %{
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
