# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.PriceStepsTest do
  use ExUnit.Case, async: true

  alias MishkaCommerceWeb.FieldTypes.PriceSteps

  @options [currency: "USD", cart: 1_000_000, price: 10_000]

  defp parse(rows, more \\ %{}),
    do: PriceSteps.parse_params(rows, Map.merge(%{options: @options}, more))

  defp row(from, price), do: %{"from_minor" => from, "price_minor" => price}

  test "each row is a cart and a price in the smallest unit" do
    assert parse(%{"0" => row("50", "3.50"), "1" => row("100", "0")}) == [
             row(5_000, 350),
             row(10_000, 0)
           ]
  end

  test "an empty row is dropped on save and stays while it is typed" do
    assert parse(%{"0" => row("", "")}) == []
    assert parse(%{"0" => row("", "")}, %{keep_blank: true}) == [%{}]
    assert parse(%{"none" => %{"none" => ""}}) == []
  end

  test "a row that is half filled, wrong or too much is refused where it stands" do
    for wrong <- [row("50", ""), row("", "3"), row("abc", "3"), row("50", "101")] do
      assert [%{"problem" => sentence}] = rows = parse(%{"0" => wrong})
      assert String.trim(sentence) != ""
      assert {:error, _sentence} = PriceSteps.validate(rows, %{})
    end

    assert {:ok, [_row]} = PriceSteps.validate(parse(%{"0" => row("50", "3")}), %{})
  end

  test "more than six rows are not kept" do
    rows = Map.new(0..8, &{to_string(&1), row("#{&1 + 1}", "1")})
    assert length(parse(rows)) == 6
  end
end
