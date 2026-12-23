# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.PriceStepsTest do
  use ExUnit.Case, async: true

  alias MishkaCommerceWeb.FieldTypes.PriceSteps

  @options [currency: "USD", cart: 10_000, price: 100]

  defp parse(rows, more \\ %{}),
    do: PriceSteps.parse_params(rows, Map.merge(%{options: @options}, more))

  defp row(from, price), do: %{"from" => from, "price" => price}

  defp kept(from, price), do: row(usd(from), usd(price))
  defp usd(amount), do: %{"amount" => amount, "currency" => "USD"}

  test "each row is a cart and a price" do
    assert parse(%{"0" => row("50", "3.50"), "1" => row("100", "0")}) == [
             kept("50.00", "3.50"),
             kept("100.00", "0.00")
           ]

    assert parse([kept("9.00", "10.00")]) == [kept("9.00", "10.00")]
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
