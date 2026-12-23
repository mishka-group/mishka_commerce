# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.WholeSentencesTest do
  @moduledoc "What a page says is one message, a list as the language writes it, and a time as the reader tells it."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Catalogue.Variant
  alias MishkaCommerce.Delivery.Rates
  alias MishkaCommerce.Orders.Bill
  alias MishkaCommerce.Settings
  alias MishkaCommerceWeb.Parts.Catalogue.{CollectionCards, ProductWords}
  alias MishkaCommerceWeb.Parts.Offers.Words
  alias MishkaCommerceWeb.Parts.Orders.OrderForms
  alias MishkaCommerceWeb.Parts.Stock.BatchCard

  defp said(text), do: Localized.unmark(text)

  test "when a discount runs" do
    waits = %{state: :scheduled, starts_on: ~D[2026-03-01], ends_on: ~D[2026-03-09]}
    assert said(Words.runs(waits)) == "starts Mar 1, 2026, ends Mar 9, 2026"
    assert said(Words.runs(%{waits | ends_on: nil})) == "starts Mar 1, 2026"
  end

  test "the rules of a collection" do
    rules = &said(CollectionCards.rules(%{match: &1, listed: %{words: &2}}))
    assert rules.(:any, ["Mug", "Cup"]) == "Mug or Cup"
    assert rules.(:all, ["Mug", "Cup", "New"]) == "Mug, Cup, and New"
  end

  test "a count of one" do
    assert said(CollectionCards.products({:exact, 1})) == "1 product"
    assert said(CollectionCards.products({:at_least, 1000})) == "1,000+ products"
    assert said(BatchCard.receive_body(batch(1))) =~ "1 unit goes on the shelf now"
    assert said(BatchCard.receive_body(batch(2))) =~ "2 units go on the shelf now"
    assert said(Settings.amount("commerce.orders.unpaid_days", 1)) == "1 day"
    assert said(Settings.amount("commerce.orders.unpaid_days", 3)) == "3 days"
  end

  defp batch(units),
    do: %{units: units, first_lines: [], line_count: 0, brings_back: 0, waiting: 0}

  test "until when an order goes out the same day" do
    assert said(Rates.arrives(:same)) =~ ~r/before 2:00\sPM/u
  end

  test "the values of a variant, in the order of the store's options" do
    options = [%{name: "Size", values: ["Big"]}, %{name: "Glaze", values: ["Moss", "Oat"]}]
    assert said(ProductWords.options(%{options: options})) == "Size: Big · Glaze: Moss, Oat"

    world =
      world()
      |> store(:kiln)
      |> person(:owner)
      |> live(:mug,
        options: [%{name: "Size", values: ["Big"]}, %{name: "Glaze", values: ["Moss"]}],
        price: 2000
      )

    %{id: id} = variant(world, :mug)
    assert {:ok, [line]} = Bill.lines([%{variant_id: id, quantity: 1}], site_id(world))
    assert line.variant_name == "Big / Moss"

    [offered] =
      Variant
      |> OrderForms.on_sale(site_id(world))
      |> Ash.read!(tenant: site_id(world), authorize?: false)

    assert said(OrderForms.sold_label(offered)) =~ "Big / Moss"
  end
end
