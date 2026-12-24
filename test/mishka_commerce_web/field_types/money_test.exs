# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.MoneyTest do
  use ExUnit.Case, async: true

  alias MishkaCommerceWeb.FieldTypes.Money, as: Typed

  defp parse(value, options \\ [currency: "USD"]),
    do: Typed.parse_params(value, %{options: options})

  defp assert_same(amount, other), do: assert(Money.equal?(amount, other))

  test "an amount is kept as money of its currency" do
    assert_same(parse("$1,234.50"), Money.new(:USD, "1234.50"))
    assert_same(parse("1234,5"), Money.new(:USD, "1234.50"))
    assert_same(parse("20", currency: "JPY"), Money.new(:JPY, 20))
    assert_same(parse("1.250", currency: "KWD"), Money.new(:KWD, "1.250"))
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
          {"0.50", [currency: "USD", min: 1], "$1.00"},
          {"11", [currency: "USD", max: 10], "$10.00"},
          {"5", [currency: nil], "Pick the store first"},
          {<<255>>, [currency: "USD"], "Type an amount in digits"}
        ] do
      refused = parse(typed, options)
      assert {:error, sentence} = Typed.validate(refused, %{})
      assert sentence =~ words
      assert Typed.text(refused, options[:currency]) == typed
    end
  end

  test "a value no box sends is refused, never raised on" do
    for hostile <- [%{}, %{"typed" => %{}}, [], ["1"], %{"problem" => "x"}, true, 1.5],
        do: assert({:error, _sentence} = hostile |> parse() |> Typed.validate(%{}))
  end

  describe "a box where nothing is an answer" do
    defp box(value, field) do
      {module, function} = {MishkaCommerceWeb.UIAdapter, &Typed.render/2}

      %{
        __changed__: nil,
        value: value,
        state: %{},
        module: module,
        id: "price",
        name: "form[price]",
        placeholder: nil,
        disabled: false,
        phx_debounce: 300
      }
      |> function.(Map.merge(%{options: [currency: "USD"], required: true}, field))
      |> Phoenix.LiveViewTest.rendered_to_string()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("input")
    end

    test "is empty while it is nothing, so what is typed stands alone" do
      for nothing <- [0, Money.new(:USD, 0), Money.new(:USD, "0.00")] do
        input = box(nothing, %{default: 0})
        assert LazyHTML.attribute(input, "value") in [[], [""]]
        assert LazyHTML.attribute(input, "placeholder") == ["0.00"]
      end

      assert %{default: 0}
             |> then(&box(Money.new(:USD, "7.5"), &1))
             |> LazyHTML.attribute("value") ==
               ["7.50"]
    end

    test "is nothing again when it is emptied, and not a box somebody forgot" do
      assert_same(
        Typed.parse_params("", %{options: [currency: "USD"], default: 0}),
        Money.new(:USD, 0)
      )
    end

    test "shows a nothing somebody typed where it is no default" do
      assert Money.new(:USD, 0) |> box(%{}) |> LazyHTML.attribute("value") == ["0.00"]
    end
  end

  test "the box shows an amount as it is typed" do
    assert Typed.text(Money.new(:USD, "1234.5"), "USD") == "1234.50"
    assert Typed.text(Money.new(:JPY, 20), "JPY") == "20"
    assert Typed.text(nil, "USD") == nil
  end
end
