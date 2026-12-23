# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.ApplyTest do
  @moduledoc "What the discounts of a cart come to, with no store and no database."

  use ExUnit.Case, async: true
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Offers.{Applied, Apply, Cart, Offer, Offered}

  defmodule Takes do
    @moduledoc "A plugin's kind that answers what the test says."
    def take_off(%{answer: answer}, _lines, _currency), do: answer.()
  end

  @mug %{id: "mug", unit: "24.00", quantity: 2, product_id: "p-mug", collection_ids: ["cups"]}
  @bowl %{id: "bowl", unit: "36.00", quantity: 1, product_id: "p-bowl"}

  defp cart(lines \\ [@mug, @bowl], facts \\ []) do
    facts = Map.merge(%{currency: "USD", delivery: "7"}, Map.new(facts))
    lines = Enum.map(lines, &said(&1, facts.currency))
    {:ok, cart} = facts |> said(facts.currency) |> Map.put(:lines, lines) |> Cart.builder()
    cart
  end

  defp said(facts, currency) do
    for {name, "" <> text} <- Map.take(facts, [:unit, :delivery, :amount, :cart_from]),
        into: facts,
        do: {name, Amount.of(currency, text)}
  end

  defp kept(applied) do
    {:ok, applied} =
      applied |> Shapes.to_data() |> Jason.encode!() |> Jason.decode!() |> Applied.builder()

    applied
  end

  defp plain(%Money{} = amount), do: Amount.plain(amount)
  defp plain(%{} = lines), do: Map.new(lines, fn {id, amount} -> {id, plain(amount)} end)

  defp offer(kind, facts \\ []) do
    {currency, facts} = Keyword.pop(facts, :currency, "USD")

    {:ok, offer} =
      %{id: "#{kind}-#{System.unique_integer([:positive])}", name: kind, kind: kind}
      |> Map.merge(Map.new(facts))
      |> said(currency)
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

      assert plain(applied.items) == "84.00"
      assert plain(applied.off) == "8.40"
      assert plain(applied.lines) == %{"mug" => "4.80", "bowl" => "3.60"}
      assert plain(applied.total) == "82.60"
      assert [part] = applied.parts
      assert {plain(part.amount), plain(part.delivery)} == {"8.40", "0.00"}
    end

    test "an amount, never more than the items cost" do
      assert plain(apply_to(cart(), offer("amount", amount: "5.00")).off) == "5.00"

      all = apply_to(cart(), offer("amount", amount: "10000.00"))
      assert plain(all.off) == "84.00"
      assert plain(all.total) == "7.00"
    end

    test "buy two, get one takes the cheapest unit off, once for every three" do
      two_one = offer("buy_x_get_y", buy_count: 2, get_count: 1)

      assert plain(apply_to(cart(), two_one).lines["mug"]) == "24.00"
      assert plain(apply_to(cart([%{@mug | quantity: 7}]), two_one).off) == "48.00"
      assert plain(apply_to(cart([%{@mug | quantity: 2}]), two_one).off) == "0.00"

      half = offer("buy_x_get_y", buy_count: 1, get_count: 1, percent: 50)
      assert plain(apply_to(cart([%{@mug | quantity: 2}]), half).off) == "12.00"
    end

    test "free delivery takes the delivery and nothing of the items" do
      applied = apply_to(cart(), offer("free_delivery"))
      assert plain(applied.off) == "0.00"
      assert plain(applied.delivery) == "0.00"
      assert plain(applied.delivery_off) == "7.00"
      assert plain(applied.total) == "84.00"
    end

    test "free delivery counts before the price of the delivery is known" do
      applied = apply_to(cart([@mug], delivery: nil), offer("free_delivery"))
      assert kinds(applied) == ["free_delivery"]
      assert applied.delivery == nil
    end

    test "one for a product or a collection leaves the other lines alone" do
      cups = offer("percent", percent: 50, collection_ids: ["cups"])
      assert plain(apply_to(cart(), cups).lines) == %{"mug" => "24.00", "bowl" => "0.00"}

      bowls = offer("amount", amount: "90.00", product_ids: ["p-bowl"])
      assert plain(apply_to(cart(), bowls).lines) == %{"mug" => "0.00", "bowl" => "36.00"}

      nobody = offer("percent", percent: 50, product_ids: ["p-vase"])
      assert reason(apply_to(cart(), nobody)) == :nothing_fits
    end
  end

  describe "which count together" do
    test "a code and an automatic one only when both allow it, the automatic one first" do
      automatic = by_itself("percent", percent: 10, together: :any)

      both = apply_to(cart(), offer("amount", amount: "10.00", together: :any), [automatic])
      assert kinds(both) == ["percent", "amount"]
      assert plain(both.off) == "18.40"

      alone = apply_to(cart(), offer("amount", amount: "10.00"), [automatic])
      assert kinds(alone) == ["amount"]
    end

    test "of two that do not go together the buyer gets the one that saves more" do
      automatic = by_itself("percent", percent: 50)
      applied = apply_to(cart(), offer("percent", percent: 10), [automatic])
      assert plain(applied.off) == "42.00"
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
      little = offer("amount", amount: "2.00")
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

      assert plain(apply_to(cart(), code, [], false).off) == "8.40"
    end

    test "no set of discounts costs the buyer more than the best one alone" do
      for {percent, amount} <- [{10, "1.00"}, {33, "50.00"}, {100, "0.01"}, {1, "99.99"}] do
        automatic = by_itself("percent", percent: percent, together: :any)
        code = offer("amount", amount: amount, together: :any)
        together = apply_to(cart(), code, [automatic]).total
        assert Amount.compare(together, apply_to(cart(), code).total) != :gt
        assert Amount.compare(together, apply_to(cart(), nil, [automatic]).total) != :gt
      end
    end
  end

  describe "the parts add up" do
    test "to the last yen, for many carts, and never below zero" do
      :rand.seed(:exsss, {1, 2, 3})

      for currency <- ["JPY", "USD", "KWD"], _cart <- 1..150 do
        costs = &(currency |> Amount.least() |> Money.mult!(Enum.random(&1)))
        nothing = Amount.of(currency, 0)
        total = &Enum.reduce(&1, nothing, fn one, sum -> Money.add!(one, sum) end)

        lines =
          for n <- 1..Enum.random(1..6),
              do: %{id: "l#{n}", unit: costs.(0..9_999), quantity: Enum.random(1..5)}

        automatic = [
          by_itself("percent", percent: Enum.random(1..100), together: :any),
          by_itself("free_delivery", together: :any)
        ]

        code =
          Enum.random([
            offer("percent", percent: Enum.random(1..100), together: :any),
            offer("amount", amount: costs.(1..20_000), together: :any),
            offer("buy_x_get_y",
              buy_count: Enum.random(1..3),
              get_count: Enum.random(1..3),
              percent: Enum.random(1..100),
              together: :any
            )
          ])

        applied = lines |> cart(currency: currency) |> apply_to(code, automatic)

        assert Amount.same?(applied.lines |> Map.values() |> total.(), applied.off)
        assert Amount.same?(applied.parts |> Enum.map(& &1.amount) |> total.(), applied.off)

        for part <- applied.parts,
            do: assert(Amount.same?(part.lines |> Map.values() |> total.(), part.amount))

        for line <- lines, off = applied.lines[line.id] do
          assert Amount.compare(off, nothing) != :lt
          assert Amount.compare(off, Money.mult!(line.unit, line.quantity)) != :gt
        end

        assert Amount.compare(applied.off, applied.items) != :gt
        assert Amount.compare(applied.total, nothing) != :lt
        applied = %{applied | plain: nil, why_not: nil}
        assert Shapes.to_data(applied) == applied |> kept() |> Shapes.to_data()
      end
    end

    test "an amount of 100 yen over three lines that cost the same" do
      lines = for n <- 1..3, do: %{id: "l#{n}", unit: "500", quantity: 1}

      applied =
        lines
        |> cart(currency: "JPY")
        |> apply_to(offer("amount", amount: "100", currency: "JPY"))

      assert applied.lines |> plain() |> Map.values() |> Enum.sort() == ["33", "33", "34"]
    end
  end

  describe "amounts whose digits mislead" do
    test "a cart of 9.00 is below 10.00, one of 100 is not, and 10 is 10.00" do
      from = offer("percent", percent: 10, cart_from: "10.00")
      costs = &cart([%{id: "one", unit: &1, quantity: 1}])

      assert reason(apply_to(costs.("9.00"), from)) == :cart_from
      for enough <- ["10", "10.00", "100"], do: refute(reason(apply_to(costs.(enough), from)))
    end

    test "the larger saving is the one that is worth more" do
      nine = by_itself("amount", amount: "9.00")
      ten = by_itself("amount", amount: "10")

      for both <- [[nine, ten], [ten, nine]],
          do: assert(plain(apply_to(cart(), nil, both).off) == "10.00")
    end

    test "the cheapest of 9.00 and 10.00 is given, however they stand" do
      lines = [%{id: "ten", unit: "10.00", quantity: 1}, %{id: "nine", unit: "9.00", quantity: 1}]
      one_one = offer("buy_x_get_y", buy_count: 1, get_count: 1)

      for lines <- [lines, Enum.reverse(lines)],
          do:
            assert(
              plain(apply_to(cart(lines), one_one).lines) == %{"ten" => "0.00", "nine" => "9.00"}
            )
    end

    test "two currencies are no cart, and are never compared" do
      euro = %{id: "one", unit: Amount.of("EUR", 9), quantity: 1}
      assert {:error, _two} = Cart.builder(%{currency: "USD", lines: [euro]})
      yen = offer("amount", amount: "500", currency: "JPY")
      assert_raise ArgumentError, fn -> apply_to(cart(), yen) end
    end

    test "a plugin's kind takes nothing in another currency, and no part of a cent" do
      for wrong <- [Amount.of("EUR", 1), Money.new(:USD, Decimal.new("0.005")), 100, "1.00", nil] do
        answer = fn -> {:ok, %{"mug" => wrong, "bowl" => Amount.of("USD", 1)}} end

        assert plain(
                 apply_to(cart(), %{offer("plugin") | plugin: Takes, data: %{answer: answer}}).lines
               ) ==
                 %{"mug" => "0.00", "bowl" => "1.00"}
      end
    end
  end

  describe "why a code does not count" do
    test "what is missing in the cart is said in money" do
      applied = apply_to(cart(), offer("percent", percent: 10, cart_from: "100.00"))
      short = Amount.of("USD", 16)

      assert applied.why_not.sentence ==
               gettext("Add {$amount} more to use this.", amount: Amount.words(short))

      assert plain(applied.off) == "0.00"

      assert Money.positive?(
               apply_to(cart(), offer("percent", percent: 10, cart_from: "84.00")).off
             )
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
          assert plain(applied.off) == "0.00"
          applied.why_not.sentence
        end

      assert length(Enum.uniq(said)) == 4
      assert reason(apply_to(cart(), :slow_down)) == :slow_down
    end

    test "a code that fails leaves the automatic one in place" do
      automatic = by_itself("percent", percent: 10)
      applied = apply_to(cart(), :unknown, [automatic])
      assert plain(applied.off) == "8.40"
      assert reason(applied) == :unknown
    end
  end

  test "an empty cart costs nothing and breaks nothing" do
    applied =
      apply_to(cart([], delivery: "0.00"), offer("percent", percent: 10), [
        by_itself("buy_x_get_y", buy_count: 1, get_count: 1)
      ])

    assert plain(applied.total) == "0.00"
    assert plain(applied.off) == "0.00"
  end
end
