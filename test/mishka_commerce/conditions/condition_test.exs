# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Conditions.ConditionTest do
  @moduledoc "One condition of a segment, for each kind of value a field may ask for."

  use ExUnit.Case, async: true

  alias MishkaCommerce.Conditions.Condition

  @ops [{"is over", "over"}]

  defp takes?(asks, condition) do
    given = Map.merge(%{"field" => "test", "op" => "over", "asks" => asks}, condition)
    match?({:ok, %Condition{}}, Condition.builder(given))
  end

  test "takes the values of the field's kind and no other" do
    amount = &%{"amount" => &1, "currency" => "USD"}

    for {kind, right, wrong} <- [
          {:text, ["Studio", "' OR 1=1 --"], ["", "  ", nil, 5, String.duplicate("a", 201)]},
          {:money, [amount.("0.00"), amount.("48.00")],
           [amount.("-1.00"), %{"amount" => "48.00"}, 4_800, "4800", nil]},
          {:number, [7, "7"], ["2.5", "2.555", "seven", "7\n", "", -1, "-1", nil]},
          {:unheard_of, [], ["anything"]}
        ] do
      asks = %{kind: kind, ops: @ops, currency: "USD"}

      for value <- right,
          do: assert({kind, value, takes?(asks, %{"value" => value})} == {kind, value, true})

      for value <- wrong,
          do: assert({kind, value, takes?(asks, %{"value" => value})} == {kind, value, false})
    end

    choice = %{kind: :choice, ops: @ops, choices: [{"yes", "yes"}, {"no", "no"}]}
    assert takes?(choice, %{"value" => "no"})
    refute takes?(choice, %{"value" => "maybe"})
    assert takes?(%{kind: :none, ops: @ops}, %{})
  end

  test "a number is held to its field's least and most, however it is written" do
    stars = %{kind: :number, ops: @ops, min: 1, max: 5}

    for value <- [9, "9", 0, "0", "4.5"], do: refute(takes?(stars, %{"value" => value}))
    for value <- [1, "1", 5, "5"], do: assert(takes?(stars, %{"value" => value}))

    halves = Map.put(stars, :decimals, 1)
    assert takes?(halves, %{"value" => "4.5"})
    for value <- ["4.55", "5.1", "0.9"], do: refute(takes?(halves, %{"value" => value}))

    assert Condition.number(stars, "4") == 4
    assert Condition.number(halves, 4) == Decimal.new(4)
    assert Condition.number(halves, "4.5") == Decimal.new("4.5")
  end

  test "compares in a way the field has, and carries no other key" do
    asks = %{kind: :text, ops: @ops}
    refute takes?(asks, %{"value" => "a", "op" => "under"})
    refute takes?(asks, %{"value" => "a", "problem" => "something"})
    assert takes?(%{kind: :text}, %{"value" => "a", "op" => nil})
  end
end
