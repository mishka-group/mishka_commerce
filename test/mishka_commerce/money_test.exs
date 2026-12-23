# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.MoneyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias MishkaCommerce.Money

  defp money(minor, currency \\ "USD") do
    {:ok, money} = Money.new(minor, currency)
    money
  end

  test "it takes a whole number of units and a known currency, and nothing else" do
    assert {:ok, %Money{minor: 1999, currency: "USD"}} = Money.new(1999, "USD")
    assert {:error, _not_whole} = Money.new(19.99, "USD")
    assert {:error, _unknown} = Money.new(1, "XYZ1")
    assert {:error, _nothing} = Money.new(1, nil)
  end

  test "amounts of two currencies are never added" do
    assert_raise FunctionClauseError, fn -> Money.add(money(1), money(1, "EUR")) end
    assert_raise FunctionClauseError, fn -> Money.subtract(money(1), money(1, "EUR")) end
  end

  test "half a unit is rounded away from zero" do
    assert Money.percent(money(50), 1).minor == 1
    assert Money.percent(money(49), 1).minor == 0
    assert Money.percent(money(-50), 1).minor == -1
    assert Money.percent(money(1999), "8.25").minor == 165
  end

  test "it converts to the units of the other currency" do
    assert {:ok, %{minor: 1495, currency: "JPY"}} = Money.convert(money(1000), "149.5", "JPY")
    assert {:ok, %{minor: 3075}} = Money.convert(money(1000), "0.3075", "KWD")
    assert {:error, _unknown} = Money.convert(money(1000), 1, "nope")
  end

  test "it is written with the decimals of its currency" do
    assert Money.format(money(1999)) =~ "19.99"
    assert Money.format(money(500, "JPY")) =~ "500"
    assert Money.digits("KWD") == 3
  end

  test "no decimal that is charged is left out, whatever the language's own habit with the currency" do
    for {minor, currency, shown} <- [
          {125_050, "HUF", "1,250.50"},
          {125_050, "COP", "1,250.50"},
          {1_250_500, "IQD", "1,250.500"},
          {125_050, "IRR", "1,250.50"},
          {1250, "JPY", "1,250"},
          {1250, "KWD", "1.250"}
        ] do
      assert Money.format(money(minor, currency)) =~ shown
      refute Money.format(money(minor, currency)) =~ shown <> "0"
    end
  end

  test "it goes to mishka_pay and back, and a payment below zero is refused" do
    for {minor, currency} <- [{1999, "USD"}, {500, "JPY"}, {1250, "KWD"}] do
      {:ok, paid} = Money.to_pay(money(minor, currency))
      assert Money.from_pay(paid) == money(minor, currency)
    end

    assert {:error, _below_zero} = Money.to_pay(money(-1))
  end

  test "the units left over go to who lost most, the earlier first" do
    assert minors(Money.allocate(money(1000), [1, 1, 1])) == [334, 333, 333]
    assert minors(Money.allocate(money(100), [0, 0])) == [50, 50]
    assert minors(Money.allocate(money(-1000), [1, 1, 1])) == [-334, -333, -333]
    assert minors(Money.allocate(money(10), [0, 1])) == [0, 10]
  end

  property "a split adds up to the whole, and no part is a unit from its share" do
    check all minor <- integer(-1_000_000..1_000_000),
              weights <- list_of(integer(0..5_000), min_length: 1, max_length: 40),
              Enum.sum(weights) > 0 do
      parts = minors(Money.allocate(money(minor), weights))
      total = Enum.sum(weights)

      assert Enum.sum(parts) == minor

      for {part, weight} <- Enum.zip(parts, weights),
          do: assert(abs(part * total - minor * weight) < total)
    end
  end

  defp minors(parts), do: Enum.map(parts, & &1.minor)
end
