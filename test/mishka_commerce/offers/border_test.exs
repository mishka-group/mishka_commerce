# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.BorderTest do
  @moduledoc """
  What a visitor controls, changed between the price they saw and the order they place. The table is the one of the handoff
  of the discounts: whatever they change, the order never has a price it should not.
  """

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers
  import MishkaCommerce.Test.Offers

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Offers
  alias MishkaCommerce.Offers.DiscountUse
  alias MishkaCommerce.Test

  @lamp "0198d3a0-0000-7000-8000-000000000001"
  @bowl "0198d3a0-0000-7000-8000-000000000002"
  @sale "0198d3a0-0000-7000-8000-000000000003"

  @lines [
    %{id: "a", unit: "30.00", quantity: 1, product_id: @lamp, collection_ids: [@sale]},
    %{id: "b", unit: "9.00", quantity: 2, product_id: @bowl, collection_ids: []}
  ]

  setup do
    world = world() |> store(:kiln) |> person(:owner) |> customer(:mara) |> customer(:finn)
    %{world: world}
  end

  # The items cost 48.00 in each of them, as they did when they were priced.
  defp same_total do
    [a, b] = @lines

    [
      quantity: [lines: [%{a | unit: "15.00", quantity: 2}, b]],
      unit_price: [lines: [%{a | unit: "26.00"}, %{b | unit: "11.00"}]],
      product: [lines: [%{a | product_id: @bowl}, b]],
      collection: [lines: [%{a | collection_ids: []}, b]],
      line_gone: [lines: [%{a | unit: "48.00"}]],
      line_added: [lines: [%{a | unit: "20.00"}, b, %{a | id: "c", unit: "10.00"}]],
      line_id: [lines: [%{a | id: "z"}, b]],
      delivery: [lines: @lines, delivery: "0.00"],
      no_delivery: [lines: @lines, delivery: nil],
      free_delivery: [lines: @lines, delivery_free: true],
      currency: [lines: @lines, currency: "EUR"]
    ]
  end

  defp uses(world),
    do: Ash.count!(DiscountUse, tenant: site_id(world), authorize?: false)

  defp changed, do: {:refuse, Offers.WhyNot.new(:price_changed).sentence}

  describe "the cart, with the same total," do
    for kind <- ["percent", "amount", "buy_x_get_y", "free_delivery"] do
      test "changed in any field ends a #{kind} discount", %{world: world} do
        facts =
          case unquote(kind) do
            "percent" -> [percent: 10]
            "amount" -> [amount: "5.00", percent: nil]
            "buy_x_get_y" -> [buy_count: 2, get_count: 1, percent: nil]
            "free_delivery" -> [percent: nil]
          end

        world = discount(world, :spring, [code: "SPRING10", kind: unquote(kind)] ++ facts)
        priced = price(world, "SPRING10", by: :mara, cart: [lines: @lines])
        assert priced.off |> Money.add!(priced.delivery_off) |> Money.positive?()

        for {what, cart} <- same_total() do
          answer = order(priced, thing(world, :mara), cart(world, cart))
          assert {what, answer} == {what, changed()}
        end

        assert uses(world) == 0
        again = cart(world, lines: Enum.reverse(@lines))
        assert {:ok, _order} = order(priced, thing(world, :mara), again)
      end
    end

    test "changed so the discount has nothing left says so", %{world: world} do
      world = Test.Catalogue.draft(world, :lamp)
      lamp = thing(world, :lamp).id
      world = discount(world, :lamps, code: "LAMPS", product_ids: [lamp])
      [a, b] = @lines
      priced = price(world, "LAMPS", by: :mara, cart: [lines: [%{a | product_id: lamp}, b]])
      cart = cart(world, lines: [%{a | product_id: @bowl}, b])

      assert {:refuse, sentence} = order(priced, thing(world, :mara), cart)
      assert sentence == Offers.WhyNot.new(:nothing_fits).sentence
    end

    test "changed with no discount at all is a price nobody saw too", %{world: world} do
      priced = price(world, nil, by: :mara, cart: [lines: @lines])
      assert order(priced, thing(world, :mara), cart(world, costs: "48.00")) == changed()
      assert {:ok, order} = order(priced, thing(world, :mara), cart(world, lines: @lines))
      assert order.uses == []
    end
  end

  test "a plugin's amount stands for the cart and the discount it was asked about", %{
    world: world
  } do
    world =
      world
      |> discount(:spring, code: "SPRING10")
      |> answer("commerce:discount:before_apply", fn payload ->
        {:ok, %{payload | amount: Amount.of("USD", 20)}}
      end)

    priced = price(world, "SPRING10", by: :mara, cart: [lines: @lines])
    assert Amount.plain(priced.off) == "20.00"
    mara = thing(world, :mara)

    for {what, cart} <- same_total(),
        do: assert({what, order(priced, mara, cart(world, cart))} == {what, changed()})

    lower = MishkaCommerce.update_discount!(thing(world, :spring), %{percent: 5}, as(world))
    assert order(priced, mara, cart(world, lines: @lines)) == changed()

    MishkaCommerce.update_discount!(lower, %{percent: 10}, as(world))
    assert {:ok, order} = order(priced, mara, cart(world, lines: @lines))
    assert [%{amount: amount}] = order.uses
    assert Amount.same?(amount, Amount.of("USD", 20))
  end

  test "an answer that was made up is worth nothing", %{world: world} do
    world = discount(world, :spring, code: "SPRING10")
    priced = price(world, "SPRING10", by: :mara)
    [part] = priced.parts

    all = Amount.of("USD", 48)

    more = %{
      priced
      | off: all,
        total: Amount.of("USD", 7),
        lines: %{"line" => all},
        parts: [%{part | amount: all, lines: %{"line" => all}}]
    }

    assert order(more, thing(world, :mara), cart(world)) == changed()
    other = %{priced | parts: [%{part | code_id: Ash.UUID.generate()}]}
    assert {:refuse, _sentence} = order(other, thing(world, :mara), cart(world))
    assert uses(world) == 0
  end

  test "the seller's edits count for who has not ordered yet, a new name does not", %{
    world: world
  } do
    world = discount(world, :spring, code: "SPRING10")
    priced = price(world, "SPRING10", by: :mara)
    named = MishkaCommerce.update_discount!(thing(world, :spring), %{name: "New"}, as(world))
    assert {:ok, _order} = order(priced, thing(world, :mara), cart(world))

    MishkaCommerce.update_discount!(named, %{percent: 5}, as(world))
    assert order(priced, thing(world, :finn), cart(world)) == changed()
  end

  test "the email of the order is who is judged, however it is written", %{world: world} do
    world =
      world
      |> discount(:first, code: "FIRST", first_order_only: true)
      |> discount(:ten, code: "TENTEN")
      |> buys(:before, "TENTEN", by: :mara)

    email = thing(world, :mara).email
    priced = price(world, "FIRST")

    for typed <- [email, String.upcase(email), "  #{email} "] do
      {:ok, who} = MishkaCommerce.Buyers.enter(%{email: typed}, site_id(world))
      assert order(priced, who, cart(world)) == {:refuse, Offers.WhyNot.new(:not_first).sentence}
    end
  end
end
