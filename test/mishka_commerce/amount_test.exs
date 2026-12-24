# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.AmountTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import Ash.Expr

  alias Ecto.Adapters.SQL.Sandbox
  alias MishkaCommerce.{Amount, Repo}
  alias MyShop.Gift

  @languages ~w(en ar fa de)

  defp usd(amount), do: money(amount, :USD)
  defp money(amount, currency), do: Money.new(currency, Decimal.new(amount))
  defp cast(value, constraints \\ []), do: Ash.Type.cast_input(Amount, value, constraints)
  defp plain(%Money{amount: amount}), do: Decimal.to_string(amount, :normal)
  defp gift(input), do: Ash.Changeset.for_create(Gift, :create, input)

  defp speak(language) do
    {:ok, locale} = Localize.put_locale(language)

    assert to_string(locale.resolved_locale_id) == language,
           "The data of #{language} is not here: MIX_ENV=test mix localize.download_locales #{Enum.join(tl(@languages), " ")}"

    assert {:ok, _data} = Localize.Locale.Provider.Cache.get(locale.resolved_locale_id)
    :ok
  end

  describe "what a row takes" do
    test "it is kept with exactly the places of its currency, however it came" do
      for {amount, currency, kept} <- [
            {"19.9", "USD", "19.90"},
            {"19.9", "usd", "19.90"},
            {5, "USD", "5.00"},
            {"500", "JPY", "500"},
            {"1.25", "KWD", "1.250"},
            {"1250.5", "HUF", "1250.50"},
            {"-5", "USD", "-5.00"}
          ],
          given <- [
            %{"amount" => amount, "currency" => currency},
            %{amount: amount, currency: currency},
            {currency, amount},
            Money.new(currency, Decimal.new(amount))
          ] do
        assert {:ok, %Money{} = money} = cast(given)
        assert {plain(money), to_string(money.currency)} == {kept, String.upcase(currency)}
      end

      assert cast(nil) == {:ok, nil}
    end

    test "more decimals than the currency has are refused, and so is what is no money" do
      for {amount, currency} <- [{"19.999", :USD}, {"10.5", :JPY}, {"1.2505", :KWD}] do
        assert {:error, [message: sentence]} = cast(money(amount, currency))
        assert sentence =~ "more decimal places than #{currency}"
        assert {:error, _said} = cast(%{"amount" => amount, "currency" => currency})
      end

      for no_money <- [
            %{"amount" => "1", "currency" => "ZZZ"},
            %{"amount" => 19.99, "currency" => "USD"},
            %{"amount" => "", "currency" => "USD"},
            %{"amount" => "1,5", "currency" => "USD"},
            %{"amount" => %{}, "currency" => ["USD"]},
            %{"amount" => "1"},
            %{{1, 2} => 3},
            ~D[2026-12-23],
            "USD 10",
            10
          ],
          do: assert({no_money, elem(cast(no_money), 0)} == {no_money, :error})
    end

    test "a refusal names the field, and a limit of the field holds" do
      assert [%{field: :price}] = gift(%{price: money("10.5", :JPY)}).errors
      assert [%{field: :wrapping}] = gift(%{wrapping: usd("-0.01")}).errors
      assert gift(%{price: usd("-0.01"), wrapping: usd("0")}).errors == []
    end

    test "a limit is said as an amount a person reads" do
      said = fn currency, value, limits ->
        {:error, error} = Ash.Type.cast_input(Amount, {currency, value}, limits)

        Enum.reduce(error, error[:message], fn {name, value}, text ->
          String.replace(text, "%{#{name}}", to_string(value))
        end)
      end

      assert said.("USD", "-0.01", min: 0) == "cannot be below zero"
      assert said.("USD", 0, min: "0.0001") == "must be more than 0"
      assert said.("USD", "9.00", min: 10) == "is at least $10.00"
      assert said.("USD", "10.01", max: 10) == "is at most $10.00"

      for value <- ["10", "10.00"],
          do:
            assert({:ok, _money} = Ash.Type.cast_input(Amount, {"USD", value}, min: 10, max: 10))
    end

    test "a car in rial can be typed, up to the most and past it" do
      assert {:ok, price} = Amount.read("25,000,000,000", "IRR")
      assert Amount.same?(price, Amount.of("IRR", 25_000_000_000))
      assert {:ok, over} = Amount.read("1000000000000.01", "USD")
      assert Amount.compare(over, Amount.of("USD", Amount.most())) == :gt
    end

    test "an amount set in the database's own update is checked too, and a sum is left to it" do
      assert {:ok, %Money{} = kept} = Ash.Type.cast_atomic(Amount, usd("5"), [])
      assert plain(kept) == "5.00"
      assert {:ok, nil} = Ash.Type.cast_atomic(Amount, nil, [])

      assert [%{field: :price}] =
               %Gift{}
               |> Ash.Changeset.for_update(:change)
               |> Ash.Changeset.atomic_update(:price, usd("0.105"))
               |> Map.fetch!(:errors)

      sum = expr(price + ^usd("1.00"))
      assert Ash.Type.cast_atomic(Amount, sum, []) == {:atomic, sum}
    end

    test "text means the same number in every language" do
      for language <- @languages do
        speak(language)
        assert {:ok, one} = cast(%{"amount" => "1.00", "currency" => "EUR"})
        assert plain(one) == "1.00"
        assert {:ok, one} = cast({"KWD", "1.250"})
        assert plain(one) == "1.250"
      end
    end

    test "`Money.new/2` reads text as the reader does, which is why none is given to it" do
      speak("de")
      assert plain(Money.new(:KWD, "1.250")) == "1250"
      assert {:error, _said} = Money.new(:EUR, "1.00")
      assert plain(Money.new(:KWD, Decimal.new("1.250"))) == "1.250"
    end

    test "it is written to an event, a snapshot and JSON as text, and read back as it was" do
      {:ok, price} = cast({"USD", "19.9"})
      kept = %{"amount" => "19.90", "currency" => "USD"}

      assert Ash.Type.dump_to_embedded(Amount, price, []) == {:ok, kept}
      assert price |> JSON.encode!() |> JSON.decode!() == kept

      for language <- @languages do
        speak(language)
        assert {:ok, back} = Ash.Type.cast_stored(Amount, kept, [])
        assert Money.equal?(back, price)
      end
    end
  end

  describe "sums" do
    test "two currencies are never added" do
      for sum <- [&Money.add!/2, &Money.sub!/2, &Money.compare!/2],
          do: assert_raise(ArgumentError, fn -> sum.(usd(1), money(1, :EUR)) end)

      assert_raise Money.ExchangeRateError, fn -> Money.sum!([usd(1), money(1, :EUR)]) end
    end

    test "nor in the database, which adds what is of one currency" do
      :ok = Sandbox.checkout(Repo)
      sum = &"SELECT sum(a)::text FROM (VALUES #{&1}) AS v(a)"

      assert %{rows: [["(USD,5.75)"]]} =
               Repo.query!(
                 sum.("('(USD,5.00)'::money_with_currency), ('(USD,0.75)'::money_with_currency)")
               )

      assert {:error, %Postgrex.Error{postgres: %{message: message}}} =
               Repo.query(
                 sum.("('(USD,5.00)'::money_with_currency), ('(JPY,75)'::money_with_currency)")
               )

      assert message =~ "Incompatible currency codes"
    end

    test "in memory an expression adds and takes away, written `a + -b`" do
      assert {:ok, %Money{} = sum} = eval(expr(^usd("10.00") + ^usd("2.50")))
      assert plain(sum) == "12.50"
      assert {:ok, %Money{} = left} = eval(expr(^usd("10.00") + -(^usd("2.50"))))
      assert plain(left) == "7.50"
    end

    test "in memory two currencies add up to nothing, not to an amount" do
      assert eval(expr(^usd("10.00") + ^money(1, :EUR))) == {:ok, nil}
    end

    test "`a - b` in memory is still nothing: the day this fails, `code_design_test` may let it go" do
      assert eval(expr(^usd("10.00") - ^usd("2.50"))) == {:ok, nil}
    end
  end

  describe "rounding" do
    test "half a unit goes away from zero, once" do
      for {amount, currency, rounded} <- [
            {"0.005", :USD, "0.01"},
            {"0.0049", :USD, "0.00"},
            {"-0.005", :USD, "-0.01"},
            {"0.125", :USD, "0.13"},
            {"2.5", :JPY, "3"},
            {"0.0005", :KWD, "0.001"}
          ],
          do: assert(plain(Amount.round(money(amount, currency))) == rounded)
    end

    test "a percent is rounded so" do
      for {amount, percent, part} <- [
            {"0.50", 1, "0.01"},
            {"0.49", 1, "0.00"},
            {"-0.50", 1, "-0.01"},
            {"19.99", "8.25", "1.65"},
            {"19.99", Decimal.new("8.25"), "1.65"}
          ],
          do: assert(plain(Amount.percent(usd(amount), percent)) == part)

      assert plain(Amount.percent(money(50, :JPY), 1)) == "1"
      assert plain(Amount.percent(money("0.050", :KWD), 1)) == "0.001"
    end
  end

  test "a currency that is written without decimals by habit keeps those that are charged" do
    for currency <- [:HUF, :IDR, :COP] do
      assert "1250.545" |> money(currency) |> Amount.round() |> plain() == "1250.55"
      assert "1250.50" |> money(currency) |> Amount.percent(10) |> plain() == "125.05"

      assert "0.50" |> money(currency) |> Amount.share([1, 1]) |> Enum.map(&plain/1) == [
               "0.25",
               "0.25"
             ]
    end
  end

  describe "a shared amount" do
    test "with no weights that count it is shared evenly" do
      assert Enum.map(Amount.share(usd(1), [0, 0]), &plain/1) == ["0.50", "0.50"]
      assert Enum.map(Amount.share(usd(1), [usd(0), usd(0)]), &plain/1) == ["0.50", "0.50"]
      assert Enum.map(Amount.share(money(3, :JPY), [0]), &plain/1) == ["3"]
    end

    test "it follows the amounts it is shared over" do
      assert Enum.map(Amount.share(usd(10), [usd(30), usd(0), usd(10)]), &plain/1) ==
               ["7.50", "0.00", "2.50"]
    end

    test "weights of two currencies are refused" do
      assert_raise ArgumentError, fn -> Amount.share(usd(1), [usd(1), money(1, :EUR)]) end
    end

    property "it adds up to the whole, and gives no line more than its weight, or less than nothing" do
      check all currency <- member_of([:USD, :JPY, :KWD, :HUF, :IDR]),
                weights <- list_of(integer(0..500), min_length: 1, max_length: 20),
                whole = Enum.sum(weights),
                whole > 0,
                units <- integer(0..whole),
                sign <- member_of([1, -1]) do
        amount = Money.from_integer(sign * units, currency)
        parts = Amount.share(amount, Enum.map(weights, &Money.from_integer(&1, currency)))

        assert Money.equal?(Money.sum!(parts), amount)

        for {part, weight} <- Enum.zip(parts, weights) do
          {_currency, unit, _exponent, _rest} = Money.to_integer_exp(part)
          assert (sign * unit) in 0..weight
        end
      end
    end
  end

  describe "for a person" do
    test "each language writes it its own way, with every decimal that is charged" do
      for {language, shown} <- [
            {"en", ["$1,234.50", "¥1,235", "1.250", "1,250.50"]},
            {"de", ["1.234,50", "1.235", "1,250", "1.250,50"]},
            {"fa", ["۱٬۲۳۴٫۵۰", "۱٬۲۳۵", "۱٫۲۵۰", "۱٬۲۵۰٫۵۰"]},
            {"ar", ["1,234.50", "1,235", "1.250", "1,250.50"]}
          ] do
        speak(language)

        amounts = [
          usd("1234.50"),
          money(1235, :JPY),
          money("1.250", :KWD),
          money("1250.50", :HUF)
        ]

        for {amount, text} <- Enum.zip(amounts, shown) do
          words = Amount.words(amount)
          assert {language, words, words =~ text} == {language, words, true}
        end
      end
    end

    test "no sum loses its last cent to the way a language shortens" do
      assert Amount.words(usd("19.99")) == "$19.99"
      assert Amount.words(usd("19.99"), fractional_digits: 0) == "$19.99"
      assert Amount.words(usd("-19.99")) == "-$19.99"
    end

    test "what stands in a box is read back as the same amount, in every language" do
      for language <- @languages,
          amount <- [usd("1234.50"), money(1235, :JPY), money("1.250", :KWD), money(5, :HUF)] do
        speak(language)

        assert {:ok, back} = amount |> Amount.typed() |> Amount.read(to_string(amount.currency))
        assert Money.equal?(back, amount)
      end

      Localize.put_locale("de")
      assert Amount.typed(usd("1234.5")) == "1234,50"
    end

    test "it is read as people write it" do
      for {text, currency, kept} <- [
            {"$1,234.50", "USD", "1234.50"},
            {"1234,5", "USD", "1234.50"},
            {"1.234,56", "USD", "1234.56"},
            {"usd 1000", "USD", "1000.00"},
            {"1.250", "KWD", "1.250"},
            {"1,000", "JPY", "1000"}
          ] do
        assert {:ok, %Money{} = money} = Amount.read(text, currency)
        assert {text, plain(money)} == {text, kept}
      end
    end

    test "what cannot be read says why" do
      for {text, currency, why} <- [
            {"1.234", "USD", :too_many_decimals},
            {"1.5", "JPY", :too_many_decimals},
            {"-5", "USD", :negative},
            {"99999999999999", "USD", :too_large},
            {"abc", "USD", :not_a_number}
          ],
          do: assert(Amount.read(text, currency) == {:error, why})
    end
  end

  test "nobody is asked for an exchange rate, so an amount is changed only by a rate that is given" do
    assert {:ok, price} = cast({"USD", "10"})
    assert {:error, _no_rates} = Money.to_currency(price, :EUR)
    assert {:ok, euros} = Money.to_currency(price, :EUR, %{USD: 1, EUR: Decimal.new("0.875")})
    assert plain(Amount.round(euros)) == "8.75"

    for name <- [Money.ExchangeRates.Supervisor, Money.ExchangeRates.Retriever],
        do: assert(Process.whereis(name) == nil)
  end

  describe "comparing" do
    test "is by the worth, and never of two currencies" do
      nine = Amount.of("USD", "9.00")
      ten = Amount.of("USD", "10.00")

      assert Amount.compare(nine, ten) == :lt
      assert Amount.compare(Money.new(:USD, 10), ten) == :eq
      assert Amount.same?(Money.new(:USD, 10), ten)
      refute Amount.same?(nil, ten)
      assert Amount.same?(nil, nil)

      assert Enum.sort([ten, nine], Amount) == [nine, ten]
      assert Enum.max([nine, ten], Amount) == ten
      assert_raise ArgumentError, fn -> Amount.compare(nine, Amount.of("EUR", 9)) end
      assert_raise ArgumentError, fn -> Enum.max([nine, Amount.of("EUR", 9)], Amount) end
    end
  end

  describe "an amount of the code" do
    test "is what the text says in every language, and a wrong one raises" do
      german = fn fun -> Localize.with_locale("de", fun) end
      assert german.(fn -> Amount.of("KWD", "1.250") end) == Money.new(:KWD, Decimal.new("1.250"))

      for wrong <- ["1,5", "", "1.005", 1.5],
          do: assert_raise(ArgumentError, fn -> Amount.of("USD", wrong) end)
    end

    test "has the smallest one of its currency, and is kept in JSON and read again" do
      assert for(code <- ["USD", "JPY", "KWD"], do: Amount.plain(Amount.least(code))) ==
               ["0.01", "1", "0.001"]

      kept = Amount.kept(Amount.of("USD", 40))
      assert kept == %{"amount" => "40.00", "currency" => "USD"}
      assert Amount.held(kept) == Amount.of("USD", "40.00")

      assert Enum.map([4000, "40", %{"amount" => "x", "currency" => "USD"}], &Amount.held/1) == [
               nil,
               nil,
               nil
             ]
    end
  end
end
