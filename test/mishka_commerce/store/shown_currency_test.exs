# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.ShownCurrencyTest do
  use MishkaCommerce.Test.Case, async: true

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Store.Helpers.Rates
  alias MishkaCommerce.Test.Hooks.{Bank, BrokenBank}

  @storefront ["admin:dashboard:commerce:storefront"]

  defp kiln, do: world() |> store(:kiln) |> person(:keeper, @storefront)

  defp add(world, code, rate),
    do: MishkaCommerce.show_currency(%{code: code, rate: rate}, as(world))

  defp read(world, price, code) do
    case world |> site_id() |> Rates.of() |> Rates.show(Amount.of("USD", price), code) do
      {:ok, shown} -> Amount.plain(shown)
      :error -> :error
    end
  end

  test "a price is shown at the typed rate, neat or to the cent, and the sum never neat" do
    world = kiln()
    {:ok, _euro} = add(world, "EUR", "0.92")
    {:ok, _yen} = add(world, "JPY", "149.3")

    assert read(world, "24.00", "EUR") == "22.99"
    assert read(world, "24.00", "JPY") == "3590"
    assert read(world, "0.00", "EUR") == "0.00"
    assert read(world, "24.00", "USD") == "24.00"
    assert read(world, "24.00", "GBP") == :error

    setting(world, "commerce.languages.round_shown", false)
    assert read(world, "24.00", "EUR") == "22.08"
    assert read(world, "24.00", "JPY") == "3583"

    rates = Rates.of(site_id(world))

    assert Rates.convert(rates, Amount.of("USD", "0.01"), "EUR") ==
             {:ok, Amount.of("EUR", "0.01")}

    assert Rates.convert(rates, Amount.of("GBP", 1), "EUR") == :error
  end

  test "a neat price is never less than nothing and keeps the decimals of its money" do
    for {price, currency, neat} <- [
          {"21.34", "USD", "21.99"},
          {"21.99", "USD", "21.99"},
          {"22.00", "USD", "21.99"},
          {"0.01", "USD", "0.99"},
          {"1493", "JPY", "1500"},
          {"1500", "JPY", "1500"},
          {"12.345", "KWD", "12.990"},
          {"0.00", "USD", "0.00"},
          {"-5.00", "USD", "-5.00"}
        ] do
      shown = currency |> Amount.of(price) |> Rates.neat() |> Amount.plain()
      assert {price, currency, shown} == {price, currency, neat}
    end
  end

  test "a currency is off, or has no rate of the store's money, and nobody reads it" do
    world = kiln()
    {:ok, euro} = add(world, "EUR", "0.92")
    assert {:ok, off} = MishkaCommerce.switch_currency(euro, %{on: false}, as(world))
    assert read(world, "24.00", "EUR") == :error
    assert {:ok, _on} = MishkaCommerce.switch_currency(off, %{on: true}, as(world))
    assert read(world, "24.00", "EUR") == "22.99"
  end

  test "what no price can be shown with is refused in its own words" do
    world = kiln()
    {:ok, _euro} = add(world, "EUR", "0.92")

    for {code, rate, why} <- [
          {"USD", "1", "The store charges in it already."},
          {"QQQ", "1", "This is no currency we know."},
          {"GBP", "0", "A rate is more than 0"},
          {"GBP", "-1", "A rate is more than 0"},
          {"GBP", "1000001", "A rate is more than 0"},
          {"GBP", "0.123456789", "no more than 8 decimal places"},
          {"GBP", nil, "is required"},
          {"EUR", "0.9", "is shown already"}
        ] do
      world |> act("adds #{code} at #{rate}", &add(&1, code, rate)) |> assert_refused(why)
    end
  end

  test "only who keeps the storefront types a rate, and the store's pages hear it" do
    world = kiln() |> listen()

    world
    |> act("adds the euro", &add(&1, "EUR", "0.92"))
    |> assert_ok()
    |> assert_announced("store", :changed)
    |> person(:packer)
    |> act("adds the pound", &add(&1, "GBP", "0.8"))
    |> assert_forbidden()
    |> person(:visitor)
    |> act("adds the pound", &add(&1, "GBP", "0.8"))
    |> assert_forbidden()

    assert [%{code: "EUR"}] = MishkaCommerce.shown_currencies!(tenant: site_id(world))
  end

  test "two people who type a rate at once do not write over each other" do
    world = kiln()
    {:ok, euro} = add(world, "EUR", "0.92")
    assert {:ok, _first} = MishkaCommerce.set_currency_rate(euro, %{rate: "0.93"}, as(world))
    assert {:error, _stale} = MishkaCommerce.set_currency_rate(euro, %{rate: "0.94"}, as(world))
    assert [%{rate: rate}] = MishkaCommerce.shown_currencies!(tenant: site_id(world))
    assert Decimal.equal?(rate, "0.93")
  end

  describe "a plugin that knows rates" do
    test "is used until the store types its own, as the store chose" do
      world = kiln()
      {:ok, _euro} = add(world, "EUR", "0.92")
      plug_in(world, Bank)
      setting(world, "commerce.languages.round_shown", false)

      assert read(world, "10.00", "EUR") == "9.00"
      setting(world, "commerce.languages.provider_rates", false)
      assert read(world, "10.00", "EUR") == "9.20"
    end

    test "tells a slip of the finger" do
      kiln()
      |> plug_in(Bank)
      |> act("types the yen the wrong way round", &add(&1, "JPY", "0.0066"))
      |> assert_refused("more than three times off")
      |> act("types it right", &add(&1, "JPY", "149"))
      |> assert_ok()
    end

    test "that fails leaves the typed rate" do
      world = kiln()
      {:ok, _euro} = add(world, "EUR", "0.92")

      assert ExUnit.CaptureLog.capture_log(fn ->
               plug_in(world, BrokenBank)
               assert read(world, "24.00", "EUR") == "22.99"
             end) =~ "BrokenBank"
    end
  end
end

defmodule MishkaCommerce.Store.BankTest do
  use MishkaCommerce.Test.MarketCase, plugin: MishkaCommerce.Test.Hooks.Bank, async: true
end

defmodule MishkaCommerce.Store.CardTextsTest do
  use MishkaCommerce.Test.TextsCase, plugin: MishkaCommerce.Test.Hooks.CardTexts, async: true
end
