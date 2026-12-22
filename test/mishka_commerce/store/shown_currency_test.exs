# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.ShownCurrencyTest do
  use MishkaCommerce.Test.Case, async: true

  alias MishkaCommerce.Money
  alias MishkaCommerce.Store.Helpers.Rates
  alias MishkaCommerce.Test.Hooks.{Bank, BrokenBank}

  @storefront ["admin:dashboard:commerce:storefront"]

  defp kiln, do: world() |> store(:kiln) |> person(:keeper, @storefront)

  defp add(world, code, rate),
    do: MishkaCommerce.show_currency(%{code: code, rate: rate}, as(world))

  defp money(minor, currency \\ "USD") do
    {:ok, money} = Money.new(minor, currency)
    money
  end

  defp read(world, minor, code) do
    case world |> site_id() |> Rates.of() |> Rates.show(money(minor), code) do
      {:ok, %{minor: shown}} -> shown
      :error -> :error
    end
  end

  test "a price is shown at the typed rate, neat or to the cent, and the sum never neat" do
    world = kiln()
    {:ok, _euro} = add(world, "EUR", "0.92")
    {:ok, _yen} = add(world, "JPY", "149.3")

    assert read(world, 2_400, "EUR") == 2_299
    assert read(world, 2_400, "JPY") == 3_590
    assert read(world, 0, "EUR") == 0
    assert read(world, 2_400, "USD") == 2_400
    assert read(world, 2_400, "GBP") == :error

    setting(world, "commerce.languages.round_shown", false)
    assert read(world, 2_400, "EUR") == 2_208
    assert read(world, 2_400, "JPY") == 3_583

    rates = Rates.of(site_id(world))
    assert {:ok, %{minor: 1, currency: "EUR"}} = Rates.convert(rates, money(1), "EUR")
  end

  test "a neat price is never less than nothing and keeps the decimals of its money" do
    for {minor, currency, neat} <- [
          {2_134, "USD", 2_199},
          {2_199, "USD", 2_199},
          {2_200, "USD", 2_199},
          {1, "USD", 99},
          {1_493, "JPY", 1_500},
          {1_500, "JPY", 1_500},
          {12_345, "KWD", 12_990},
          {0, "USD", 0},
          {-500, "USD", -500}
        ],
        do:
          assert(
            {minor, currency, Rates.neat(money(minor, currency)).minor} == {minor, currency, neat}
          )
  end

  test "a currency is off, or has no rate of the store's money, and nobody reads it" do
    world = kiln()
    {:ok, euro} = add(world, "EUR", "0.92")
    assert {:ok, off} = MishkaCommerce.switch_currency(euro, %{on: false}, as(world))
    assert read(world, 2_400, "EUR") == :error
    assert {:ok, _on} = MishkaCommerce.switch_currency(off, %{on: true}, as(world))
    assert read(world, 2_400, "EUR") == 2_299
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

      assert read(world, 1_000, "EUR") == 900
      setting(world, "commerce.languages.provider_rates", false)
      assert read(world, 1_000, "EUR") == 920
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
               assert read(world, 2_400, "EUR") == 2_299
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
