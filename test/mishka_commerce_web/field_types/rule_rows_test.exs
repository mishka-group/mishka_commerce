# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.RuleRowsTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Samples
  alias MishkaCommerceWeb.FieldTypes.RuleRows

  @conditions Samples.conditions(nil)
  @fifty %{"amount" => "50.00", "currency" => "USD"}

  defp parse(rows, more \\ %{}),
    do: RuleRows.parse_params(rows, Map.merge(%{options: @conditions}, more))

  defp problem(row) do
    [%{"problem" => sentence} = kept] = rows = parse([row])
    assert {:error, _one_needs_a_look} = RuleRows.validate(rows, %{})
    assert parse(rows) == rows
    {kept["value"], sentence}
  end

  test "each kind of value is kept as what it is, in the order of the rows" do
    posted = %{
      "none" => %{"field" => ""},
      "0" => %{"field" => "total", "op" => "at_least", "value" => "50"},
      "1" => %{"field" => "weight", "op" => "over", "value" => "2,5"},
      "2" => %{"field" => "country", "op" => "not", "value" => "FR"},
      "3" => %{"field" => "tag", "op" => "is", "value" => " blue "},
      "4" => %{"field" => "first", "value" => "x"}
    }

    rows = [
      %{"field" => "total", "op" => "at_least", "value" => @fifty},
      %{"field" => "weight", "op" => "over", "value" => "2.5"},
      %{"field" => "country", "op" => "not", "value" => "FR"},
      %{"field" => "tag", "op" => "is", "value" => "blue"},
      %{"field" => "first"}
    ]

    assert parse(posted) == rows
    assert parse(rows) == rows
    assert {:ok, ^rows} = RuleRows.validate(rows, %{})
  end

  test "the comparison and the value follow what is asked about" do
    assert [%{"field" => "country", "op" => "is", "value" => "DE"}] =
             parse([
               %{"field" => "country", "was" => "total", "op" => "at_least", "value" => "50"}
             ])

    assert [%{"field" => "weight", "value" => nil}] =
             parse([%{"field" => "weight", "was" => "total", "value" => "50"}], %{
               keep_blank: true
             })
  end

  test "a value that is not right stays as typed, and its row says why" do
    assert {"lots", sentence} = problem(%{"field" => "total", "value" => "lots"})
    assert sentence =~ "amount in digits"
    assert {"40", sentence} = problem(%{"field" => "weight", "value" => "40"})
    assert sentence =~ "or less"
    assert {"x", _sentence} = problem(%{"field" => "weight", "value" => "x"})
    assert {nil, sentence} = problem(%{"field" => "tag", "value" => " "})
    assert sentence =~ "Fill in the value"
  end

  test "a new row stays while the form is filled in, and is dropped on save" do
    assert parse([%{}], %{keep_blank: true}) == [%{}]
    assert parse([%{}]) == []
    assert parse(%{"none" => %{"field" => ""}}) == []
  end

  test "whatever is sent, nothing unknown is taken and nothing raises" do
    for hostile <- [
          nil,
          "x",
          [1, "a", nil],
          [%{"field" => "password", "value" => "x"}],
          [%{"field" => %{}, "value" => []}],
          %{"0" => "x"}
        ],
        do: assert(parse(hostile) == [])

    assert [%{"op" => "is", "value" => "DE"}] =
             parse([%{"field" => "country", "op" => "drop", "value" => %{}}])

    many = for _row <- 1..500, do: %{"field" => "first"}
    assert {:error, _too_many} = many |> parse() |> RuleRows.validate(%{})
  end

  test "the rows read as sentences" do
    rows = [
      %{"field" => "total", "op" => "at_least", "value" => @fifty},
      %{"field" => "weight", "op" => "over", "value" => 3},
      %{"field" => "country", "op" => "is", "value" => "DE"}
    ]

    assert RuleRows.shown(rows, %{options: @conditions}, %{}) ==
             "Order total is at least $50.00\nWeight is over 3 kg\nCountry is Germany"
  end
end
