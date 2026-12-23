# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.PriceTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Storefront

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Storefront.{Items, Price}
  alias MishkaCommerce.Test

  defp price(world, name, opts \\ []) do
    visitor = visitor(world, opts)

    [item] =
      Items.cards([Ash.load!(thing(world, name), Items.loads(visitor), as(world))], visitor)

    item.price
  end

  test "one price is said as it is, with the tax in words" do
    world = world() |> store(:plain) |> live(:mug, price: 2800)

    assert %{now: "$28.00", from?: false, before: nil, up_to: nil, tax: :included} =
             price(world, :mug)

    Test.put!(store(world), "commerce.tax.in_prices", false)
    assert %{tax: :added} = price(world, :mug)
  end

  test "a product with no tax says nothing of it" do
    world = world() |> store(:plain) |> live(:book, tax_kind: "none")
    assert %{tax: nil} = price(world, :book)
  end

  test "of several prices the lowest is said, with what the most is" do
    variants = [
      %{option_values: %{"Size" => "S"}, price: 2000},
      %{option_values: %{"Size" => "L"}, price: 3500}
    ]

    options = [%{name: "Size", values: ["S", "L"]}]
    world = world() |> store(:plain) |> live(:bowl, options: options, variants: variants)

    assert %{now: "$20.00", from?: true, up_to: "$35.00"} = price(world, :bowl)
  end

  test "a sale says the price before, and only a higher one" do
    sale = [%{price: 1500, compare_at: 2000}]
    world = world() |> store(:plain) |> live(:cup, variants: sale)
    assert %{now: "$15.00", before: "$20.00", percent_off: 25, off: off} = price(world, :cup)
    assert MishkaCmsCore.Localized.unmark(off) == "-25%"
  end

  test "a visitor reads their own currency, and is told what is charged" do
    world = world() |> store(:plain) |> live(:mug, price: 1000) |> person(:owner)
    MishkaCommerce.show_currency!(%{code: "EUR", rate: "0.50"}, as(world))
    world = person(world, :visitor)

    assert %{now: "€4.99", charged: "$10.00", amount: amount} =
             price(world, :mug, currency: "EUR")

    assert amount == Amount.of("USD", 10)

    assert %{now: "$10.00", charged: nil} = price(world, :mug, currency: "GBP")
  end

  test "a limit typed in another currency is turned back so that no product is lost" do
    world = world() |> store(:plain) |> person(:owner)
    MishkaCommerce.show_currency!(%{code: "EUR", rate: "0.92"}, as(world))
    visitor = visitor(world, currency: "EUR")

    assert Price.limit(visitor, "10", :least) == Amount.of("USD", "10.86")
    assert Price.limit(visitor, "10", :most) == Amount.of("USD", "10.87")
    assert Price.limit(visitor, "ten", :most) == nil
    assert Price.limit(visitor(world), "12.50", :most) == Amount.of("USD", "12.50")
  end
end
