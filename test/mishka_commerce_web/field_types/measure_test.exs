# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.MeasureTest do
  use ExUnit.Case, async: true

  import MishkaCmsCore.Test.Text, only: [unmarked: 1]

  alias MishkaCommerceWeb.FieldTypes.Measure

  test "a weight is typed in the unit of the store and kept in grams" do
    assert Measure.read("400", Measure.grams(:metric)) == {:ok, 400}
    assert Measure.read("14.1", Measure.grams(:imperial)) == {:ok, 400}
    assert Measure.text(400, Measure.grams(:imperial)) == "14.1"
    assert Measure.text(400, Measure.grams(:metric)) == "400"
  end

  test "nothing typed is nothing, and what was typed stays with a sentence" do
    options = Measure.grams(:metric, min: 1, max: 20_000)
    parse = &Measure.parse_params(&1, %{options: options})
    assert parse.("  ") == nil
    assert parse.("250") == 250

    for {typed, words} <- [
          {"heavy", "Type a number"},
          {"1.5", "whole number"},
          {"0", "1 or more"},
          {"20001", "20,000 or less"}
        ] do
      assert %{"typed" => ^typed} = refused = parse.(typed)
      assert {:error, sentence} = Measure.validate(refused, %{})
      assert unmarked(sentence) =~ words
      assert parse.(refused) == refused
    end
  end

  test "a value no box sends is nothing" do
    for hostile <- [%{}, [], ["1"], true],
        do: assert(Measure.read(hostile, Measure.grams(:metric)) == {:ok, nil})
  end
end
