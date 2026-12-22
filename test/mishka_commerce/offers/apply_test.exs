# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.ApplyTest do
  @moduledoc "What the discounts of a cart come to, with no store and no database."

  use ExUnit.Case, async: true
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Money
  alias MishkaCommerce.Offers.{Apply, Cart, Offer, Offered}

  @mug %{id: "mug", unit_minor: 2_400, quantity: 2, product_id: "p-mug", collection_ids: ["cups"]}
  @bowl %{id: "bowl", unit_minor: 3_600, quantity: 1, product_id: "p-bowl"}

  defp cart(lines \\ [@mug, @bowl], facts \\ []) do
    {:ok, cart} =
      %{currency: "USD", lines: lines, delivery_minor: 700}
      |> Map.merge(Map.new(facts))
      |> Cart.builder()

    cart
  end

  defp offer(kind, facts \\ []) do
    {:ok, offer} =
      %{id: "#{kind}-#{System.unique_integer([:positive])}", name: kind, kind: kind}
      |> Map.merge(Map.new(facts))
      |> Offer.builder()

    offer
  end

  defp by_itself(kind, facts), do: offer(kind, [automatic: true] ++ facts)

  defp apply_to(cart, code, automatic \\ [], with? \\ true) do
    {:ok, offered} = Offered.builder(%{with_free_delivery: with?})
    Apply.apply(cart, %{offered | code: code, automatic: automatic})
  end

  defp kinds(applied), do: Enum.map(applied.parts, & &1.kind)
  defp reason(%{why_not: nil}), do: nil
  defp reason(%{why_not: %{reason: reason}}), do: reason

  describe "what each kind takes off" do
    test "a percent of the items, parted over the lines" do
      applied = apply_to(cart(), offer("percent", percent: 10))

      assert applied.items_minor == 8_400
      assert applied.off_minor == 840
      assert applied.lines == %{"mug" => 480, "bowl" => 360}
      assert applied.total_minor == 8_400 - 840 + 700
      assert [%{amount_minor: 840, delivery_minor: 0}] = applied.parts
    end

    test "an amount, never more than the items cost" do
      assert apply_to(cart(), offer("amount", amount_minor: 500)).off_minor == 500

      all = apply_to(cart(), offer("amount", amount_minor: 1_000_000))
      assert all.off_minor == 8_400
      assert all.total_minor == 700
    end

    test "buy two, get one takes the cheapest unit off, once for every three" do
      two_one = offer("buy_x_get_y", buy_count: 2, get_count: 1)

      assert apply_to(cart(), two_one).lines["mug"] == 2_400
      assert apply_to(cart([%{@mug | quantity: 7}]), two_one).off_minor == 2 * 2_400
      assert apply_to(cart([%{@mug | quantity: 2}]), two_one).off_minor == 0

      half = offer("buy_x_get_y", buy_count: 1, get_count: 1, percent: 50)
      assert apply_to(cart([%{@mug | quantity: 2}]), half).off_minor == 1_200
    end

    test "free delivery takes the delivery and nothing of the items" do
      applied = apply_to(cart(), offer("free_delivery"))
      assert applied.off_minor == 0
      assert applied.delivery_minor == 0
      assert applied.delivery_off_minor == 700
      assert applied.total_minor == 8_400
    end

    test "free delivery counts before the price of the delivery is known" do
      applied = apply_to(cart([@mug], delivery_minor: nil), offer("free_delivery"))
      assert kinds(applied) == ["free_delivery"]
      assert applied.delivery_minor == nil
    end

    test "one for a product or a collection leaves the other lines alone" do
      cups = offer("percent", percent: 50, collection_ids: ["cups"])
      assert apply_to(cart(), cups).lines == %{"mug" => 2_400, "bowl" => 0}

      bowls = offer("amount", amount_minor: 9_000, product_ids: ["p-bowl"])
      assert apply_to(cart(), bowls).lines == %{"mug" => 0, "bowl" => 3_600}

      nobody = offer("percent", percent: 50, product_ids: ["p-vase"])
      assert reason(apply_to(cart(), nobody)) == :nothing_fits
    end
  end

  describe "which count together" do
    test "a code and an automatic one only when both allow it, the automatic one first" do
      automatic = by_itself("percent", percent: 10, together: :any)

      both = apply_to(cart(), offer("amount", amount_minor: 1_000, together: :any), [automatic])
      assert kinds(both) == ["percent", "amount"]
      assert both.off_minor == 840 + 1_000

      alone = apply_to(cart(), offer("amount", amount_minor: 1_000), [automatic])
      assert kinds(alone) == ["amount"]
    end

    test "of two that do not go together the buyer gets the one that saves more" do
      automatic = by_itself("percent", percent: 50)
      applied = apply_to(cart(), offer("percent", percent: 10), [automatic])
      assert applied.off_minor == 4_200
      assert reason(applied) == :saves_less
    end

    test "of two automatic ones the bigger saving wins, even when both allow any other" do
      small = by_itself("percent", percent: 10, together: :any)
      big = by_itself("percent", percent: 20, together: :any)
      assert [%{discount_id: id}] = apply_to(cart(), nil, [small, big]).parts
      assert id == big.id
    end

    test "with nothing else, free delivery wins where it saves more, and the code says so" do
      free = by_itself("free_delivery", together: :any)
      little = offer("amount", amount_minor: 200)
      applied = apply_to(cart(), little, [free])
      assert kinds(applied) == ["free_delivery"]
      assert reason(applied) == :delivery_saves_more

      with_delivery = %{little | together: :delivery}
      assert kinds(apply_to(cart(), with_delivery, [free])) == ["amount", "free_delivery"]
    end

    test "with the switch off a cart with free delivery takes no code" do
      code = offer("percent", percent: 10, together: :any)
      free = by_itself("free_delivery", together: :any)

      assert reason(apply_to(cart(), code, [free], false)) == :free_delivery

      assert reason(apply_to(cart([@mug], delivery_free: true), code, [], false)) ==
               :free_delivery

      assert apply_to(cart(), code, [], false).off_minor == 840
    end

    test "no set of discounts costs the buyer more than the best one alone" do
      for {percent, amount} <- [{10, 100}, {33, 5_000}, {100, 1}, {1, 9_999}] do
        automatic = by_itself("percent", percent: percent, together: :any)
        code = offer("amount", amount_minor: amount, together: :any)
        together = apply_to(cart(), code, [automatic]).total_minor
        assert together <= apply_to(cart(), code).total_minor
        assert together <= apply_to(cart(), nil, [automatic]).total_minor
      end
    end
  end

  describe "the parts add up" do
    test "to the last yen, for many carts, and never below zero" do
      :rand.seed(:exsss, {1, 2, 3})

      for currency <- ["JPY", "USD"], _cart <- 1..150 do
        lines =
          for n <- 1..Enum.random(1..6),
              do: %{id: "l#{n}", unit_minor: Enum.random(0..9_999), quantity: Enum.random(1..5)}

        automatic = [
          by_itself("percent", percent: Enum.random(1..100), together: :any),
          by_itself("free_delivery", together: :any)
        ]

        code =
          Enum.random([
            offer("percent", percent: Enum.random(1..100), together: :any),
            offer("amount", amount_minor: Enum.random(1..20_000), together: :any),
            offer("buy_x_get_y",
              buy_count: Enum.random(1..3),
              get_count: Enum.random(1..3),
              percent: Enum.random(1..100),
              together: :any
            )
          ])

        applied = lines |> cart(currency: currency) |> apply_to(code, automatic)

        assert applied.lines |> Map.values() |> Enum.sum() == applied.off_minor
        assert applied.parts |> Enum.sum_by(& &1.amount_minor) == applied.off_minor

        for part <- applied.parts,
            do: assert(part.lines |> Map.values() |> Enum.sum() == part.amount_minor)

        for line <- lines,
            do: assert(applied.lines[line.id] in 0..(line.unit_minor * line.quantity))

        assert applied.off_minor <= applied.items_minor
        assert applied.total_minor >= 0
      end
    end

    test "an amount of 100 yen over three lines that cost the same" do
      lines = for n <- 1..3, do: %{id: "l#{n}", unit_minor: 500, quantity: 1}
      applied = lines |> cart(currency: "JPY") |> apply_to(offer("amount", amount_minor: 100))
      assert applied.lines |> Map.values() |> Enum.sort() == [33, 33, 34]
    end
  end

  describe "why a code does not count" do
    test "what is missing in the cart is said in money" do
      applied = apply_to(cart(), offer("percent", percent: 10, cart_from_minor: 10_000))
      {:ok, short} = Money.new(1_600, "USD")

      assert applied.why_not.sentence ==
               gettext("Add {$amount} more to use this.", amount: Money.format(short))

      assert applied.off_minor == 0
      assert apply_to(cart(), offer("percent", percent: 10, cart_from_minor: 8_400)).off_minor > 0
    end

    test "a guesser reads the same for a code there is not and one that does not run yet" do
      said =
        for state <- [:draft, :off, :scheduled] do
          applied = apply_to(cart(), offer("percent", percent: 10, state: state))
          assert reason(applied) == state
          refute applied.why_not.told_staff == applied.why_not.sentence
          applied.why_not.sentence
        end

      assert Enum.uniq(said) == [apply_to(cart(), :unknown).why_not.sentence]
    end

    test "each thing true of the buyer has words of its own, and takes nothing off" do
      closed = [:not_yours, :not_first, :used_before, :code_used]

      said =
        for why <- closed do
          applied = apply_to(cart(), offer("percent", percent: 10, closed: why))
          assert reason(applied) == why
          assert applied.off_minor == 0
          applied.why_not.sentence
        end

      assert length(Enum.uniq(said)) == 4
      assert reason(apply_to(cart(), :slow_down)) == :slow_down
    end

    test "a code that fails leaves the automatic one in place" do
      automatic = by_itself("percent", percent: 10)
      applied = apply_to(cart(), :unknown, [automatic])
      assert applied.off_minor == 840
      assert reason(applied) == :unknown
    end
  end

  test "an empty cart costs nothing and breaks nothing" do
    applied =
      apply_to(cart([], delivery_minor: 0), offer("percent", percent: 10), [
        by_itself("buy_x_get_y", buy_count: 1, get_count: 1)
      ])

    assert applied.total_minor == 0
    assert applied.off_minor == 0
  end
end
