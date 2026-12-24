# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.WholeSentencesTest do
  @moduledoc "What a page says is one message, a list as the language writes it, and a time as the reader tells it."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Catalogue.Variant
  alias MishkaCommerce.Delivery.Rates
  alias MishkaCommerce.Orders.Bill
  alias MishkaCommerce.Settings
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Catalogue.{CollectionCards, ProductWords}
  alias MishkaCommerceWeb.Parts.Extend.PluginWords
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

  test "with no plugin installed nobody is told that every one is on" do
    assert PluginWords.off_of(0, 0) == "none is installed yet"
    assert PluginWords.off_of(0, 2) == "every one is on"
    assert PluginWords.off_of(1, 2) =~ "1 plugin"
  end

  test "on a phone the steps of an order fit in the line, and the one it stands at has its name" do
    steps = [
      %{label: "Paid", state: :done},
      %{label: "Packed", state: :now, note: "today"},
      %{label: "Shipped", state: :next}
    ]

    assert [paid, packed, shipped] =
             (&Components.steps_strip/1)
             |> render_component(steps: steps)
             |> LazyHTML.from_fragment()
             |> LazyHTML.query("li")
             |> Enum.map(&LazyHTML.to_html/1)

    assert packed =~ ~s(aria-current="step")
    refute packed =~ "max-sm:sr-only"
    for hidden <- [paid, shipped], do: assert(hidden =~ "max-sm:sr-only")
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
