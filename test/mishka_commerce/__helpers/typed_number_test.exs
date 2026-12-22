# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.TypedNumberTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Helpers.TypedNumber

  defp read(text, opts \\ []) do
    with {:ok, number} <- TypedNumber.read(text, opts), do: Decimal.to_string(number, :normal)
  end

  test "a number is read as people write it, here and elsewhere" do
    for {typed, number} <- [
          {"1234", "1234"},
          {" 1,234.50 ", "1234.5"},
          {"1.234.567,89", "1234567.89"},
          {"1234,5", "1234.5"},
          {"1 234,56", "1234.56"},
          {"12,34,567.5", "1234567.5"},
          {"1'234.50", "1234.5"},
          {".5", "0.5"},
          {"۱۲٫۵", "12.5"},
          {"٣", "3"},
          {"2.00", "2"}
        ],
        do: assert({typed, read(typed)} == {typed, number})
  end

  test "one mark with three digits after it is what the reader's language makes of it" do
    assert read("1,234") == "1234"
    assert read("1.234", decimals: 3) == "1.234"
    assert read("0,006", decimals: 8) == "0.006"
    assert read("0.0066", decimals: 8) == "0.0066"
    assert read("1.234", marks: {",", "."}) == "1234"
    assert read("1,234", marks: {",", "."}, decimals: 3) == "1.234"
  end

  test "what is no number is refused with the reason, whatever is sent" do
    for {typed, reason} <- [
          {"", :not_a_number},
          {"abc", :not_a_number},
          {".", :not_a_number},
          {"1e9", :not_a_number},
          {"1..2", :not_a_number},
          {"1,2,3", :not_a_number},
          {"<b>1</b>", :not_a_number},
          {"1; DROP TABLE", :not_a_number},
          {<<255, 254>>, :not_a_number},
          {String.duplicate("9", 5_000), :not_a_number},
          {"-3", :negative},
          {"(3)", :negative},
          {"1.234", :too_many_decimals},
          {"99999999999", :too_large}
        ],
        do: assert({typed, read(typed)} == {typed, {:error, reason}})
  end

  test "the text of a box is what was typed, also beside its problem, and nothing for what no box sends" do
    for {value, text} <- [
          {"1,5", "1,5"},
          {%{"typed" => "1,5", "problem" => "No"}, "1,5"},
          {12, "12"},
          {nil, ""},
          {%{"typed" => %{}}, ""},
          {["1"], ""}
        ],
        do: assert({value, TypedNumber.typed(value)} == {value, text})
  end
end
