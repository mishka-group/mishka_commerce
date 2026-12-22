# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.MoneyTest do
  use ExUnit.Case, async: true

  alias MishkaCommerceWeb.FieldTypes.Money

  defp parse(value, options \\ [currency: "USD"]),
    do: Money.parse_params(value, %{options: options})

  test "an amount is kept in the smallest unit of its currency" do
    assert parse("$1,234.50") == 123_450
    assert parse("1234,5") == 123_450
    assert parse("20", currency: "JPY") == 20
    assert parse("1.250", currency: "KWD") == 1_250
    assert parse("  ") == nil
    assert parse(nil) == nil
  end

  test "reading what was read changes nothing, right or wrong" do
    for typed <- ["12.30", "abc", "-1", "1.234", ""] do
      once = parse(typed)
      assert {typed, parse(once)} == {typed, once}
    end
  end

  test "a refused amount keeps what was typed and says what to type instead" do
    for {typed, options, words} <- [
          {"abc", [currency: "USD"], "Type an amount in digits"},
          {"-5", [currency: "USD"], "cannot be below zero"},
          {"1.234", [currency: "USD"], "2"},
          {"1.5", [currency: "JPY"], "no decimals"},
          {"0.50", [currency: "USD", min: 100], "$1.00"},
          {"11", [currency: "USD", max: 1_000], "$10.00"},
          {"5", [currency: nil], "Pick the store first"},
          {<<255>>, [currency: "USD"], "Type an amount in digits"}
        ] do
      refused = parse(typed, options)
      assert {:error, sentence} = Money.validate(refused, %{})
      assert sentence =~ words
      assert Money.text(refused, options[:currency]) == typed
    end
  end

  test "a value no box sends is refused, never raised on" do
    for hostile <- [%{}, %{"typed" => %{}}, [], ["1"], %{"problem" => "x"}, true, 1.5],
        do: assert({:error, _sentence} = hostile |> parse() |> Money.validate(%{}))
  end

  test "the box shows an amount as it is typed" do
    assert Money.text(123_450, "USD") == "1234.50"
    assert Money.text(20, "JPY") == "20"
    assert Money.text(nil, "USD") == nil
  end
end
