# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.MoneyTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Amount
  alias MyShop.Gift

  test "an attribute takes what JSON gives, and nothing below its limit" do
    wrap =
      &Ash.Changeset.for_create(Gift, :create, %{wrapping: %{"amount" => &1, "currency" => "USD"}})

    assert wrap.("2.5").errors == []
    assert [%{field: :wrapping}] = wrap.("-1").errors
  end

  test "a line is multiplied, taxed and written" do
    price = Money.new(:USD, Decimal.new("19.99"))
    three = Money.mult!(price, 3)
    tax = Amount.percent(three, "8.25")
    total = Money.add!(three, tax)

    assert Amount.words(tax) == "$4.95"

    assert Amount.words(total) == "$64.92"
  end

  test "a discount is shared over the lines" do
    [mug, bowl] = Amount.share(Money.new(:USD, 5), [Money.new(:USD, 30), Money.new(:USD, 10)])

    assert {Amount.words(mug), Amount.words(bowl)} == {"$3.75", "$1.25"}
  end
end
