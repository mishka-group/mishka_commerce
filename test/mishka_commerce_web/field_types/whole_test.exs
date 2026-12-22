# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.WholeTest do
  use ExUnit.Case, async: true

  alias MishkaCommerceWeb.FieldTypes.Whole

  @bounds %{min: 0, max: 99_999}

  defp parse(value, bounds \\ @bounds), do: Whole.parse_params(value, bounds)

  test "a number is read as people type it" do
    for {typed, number} <- [
          {"12", 12},
          {" 1,250 ", 1_250},
          {"1 250", 1_250},
          {"١٢٥٠", 1_250},
          {"12.0", 12},
          {"", nil},
          {nil, nil},
          {7, 7}
        ],
        do: assert({typed, parse(typed)} == {typed, number})
  end

  test "what is no whole number, or too many, stays typed and says what to type" do
    for typed <- ["1.5", "1,5", "abc", "-3", "100,000", "3-1", <<255>>] do
      refused = parse(typed)
      assert %{"typed" => ^typed} = refused
      assert {:error, sentence} = Whole.validate(refused, @bounds)
      assert sentence =~ "Type a whole number from"
      assert sentence =~ "99,999"
      assert parse(refused) == refused
    end
  end

  test "a value no box sends is refused, never raised on" do
    for hostile <- [%{}, %{"typed" => %{}}, [], ["1"], true, 1.5],
        do: assert({:error, _sentence} = hostile |> parse() |> Whole.validate(@bounds))
  end

  test "with one bound or none the sentence names what there is" do
    assert {:error, one} = "0" |> parse(%{min: 1}) |> Whole.validate(%{})
    assert one =~ "or more"
    assert {:error, none} = "x" |> parse(%{}) |> Whole.validate(%{})
    assert none =~ "such as 12"
  end
end
