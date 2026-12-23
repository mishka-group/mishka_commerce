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
    for {kind, right, wrong} <- [
          {:text, ["Studio", "' OR 1=1 --"], ["", "  ", nil, 5, String.duplicate("a", 201)]},
          {:money, [0, 4_800], [-1, "4800", nil]},
          {:number, [7, "7", "2.55"], ["2.555", "seven", "7\n", "", nil]},
          {:unheard_of, [], ["anything"]}
        ] do
      asks = %{kind: kind, ops: @ops}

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

  test "compares in a way the field has, and carries no other key" do
    asks = %{kind: :text, ops: @ops}
    refute takes?(asks, %{"value" => "a", "op" => "under"})
    refute takes?(asks, %{"value" => "a", "problem" => "something"})
    assert takes?(%{kind: :text}, %{"value" => "a", "op" => nil})
  end
end
