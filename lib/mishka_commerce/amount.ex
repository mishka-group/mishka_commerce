# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Amount do
  @moduledoc """
  The type of every amount of money, and the few things ex_money leaves to a shop (ADR 0050).

  An amount is ex_money's `Money`, stored by ash_money. This type is `AshMoney.Types.Money` with a check before it, so a
  row, an argument and a calculation never hold what cannot be charged:

      attribute :price, MishkaCommerce.Amount, public?: true

  It takes a `Money`, a map with `amount` and `currency` (JSON's, or with atom keys) or `{currency, amount}`. It refuses
  an unknown currency, a float, and more decimals than the currency has (none for JPY, two for USD and HUF, three for KWD),
  and it keeps exactly those places. Text is a number with a point in every language, `"1250.50"`: the library would read
  `"1.250"` dinars as 1,250 for a German reader, and refuse `"1.00"`. An amount may be below zero; a field that may not says
  `constraints: [min: 0]`, and a price a person types `max: Amount.most()`; both are said to them as amounts. A limit does
  not hold a sum the database works out (`atomic_update/3`): that needs a check constraint.

  Add, take away, multiply and compare with `Money`'s own functions (`Money.add!/2`, `Money.mult!/2`, `Money.compare!/2`).
  Two currencies are never added: those raise.

  **Rounding is half up, away from zero**, and is written here alone (`round/1`): 0.5 of a cent becomes 1 and -0.5
  becomes -1, so a refund takes back what the sale rounded.
  """

  use Ash.Type.NewType, subtype_of: AshMoney.Types.Money

  use Gettext, backend: MishkaCmsCore.Gettext

  import Kernel, except: [round: 1]

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.TypedNumber
  alias MishkaPay.Money, as: PayMoney

  @most 1_000_000_000_000
  @readable 9_999_999_999_999

  @typedoc "A percent: whole, exact, or as text (`\"8.25\"`)."
  @type exact :: integer() | Decimal.t() | String.t()

  @impl Ash.Type
  def cast_input(value, constraints) do
    with {:ok, :amount, checked} <- PayMoney.signed_field(:amount, given(value)),
         {:ok, money} <- super(checked, Keyword.drop(constraints, [:min, :max])) do
      apply_constraints(money, constraints)
    else
      {:error, :amount, sentence} -> {:error, message: sentence}
      wrong -> wrong
    end
  end

  @impl Ash.Type
  def apply_constraints(%Money{} = money, constraints) do
    {limits, others} = Keyword.split(constraints, [:min, :max])

    with {:ok, money} <- super(money, others),
         :ok <- above(money, limits[:min]),
         :ok <- below(money, limits[:max]),
         do: {:ok, money}
  end

  def apply_constraints(nothing, constraints), do: super(nothing, constraints)

  defp above(_money, nil), do: :ok

  defp above(%Money{amount: amount, currency: currency}, least) do
    cond do
      not Decimal.lt?(amount, least) ->
        :ok

      not Decimal.gt?(least, 0) ->
        {:error, message: dgettext_noop("errors", "cannot be below zero")}

      Decimal.lt?(least, least(currency).amount) ->
        {:error, message: dgettext_noop("errors", "must be more than 0")}

      true ->
        {:error,
         message: dgettext_noop("errors", "is at least %{least}"),
         least: words(of(currency, least))}
    end
  end

  defp below(_money, nil), do: :ok

  defp below(%Money{amount: amount, currency: currency}, most) do
    if Decimal.gt?(amount, most),
      do:
        {:error,
         message: dgettext_noop("errors", "is at most %{most}"), most: words(of(currency, most))},
      else: :ok
  end

  @doc """
  The most one price or one cost may be, in whole units of any currency: enough for a car in rial. A sum of many has no such
  limit, and a payment provider that takes less says so itself.
  """
  @spec most() :: pos_integer()
  def most, do: @most

  defp given(nil), do: nil
  defp given(%Money{} = money), do: money
  defp given({currency, amount}), do: %{amount: amount, currency: currency}
  defp given(%{"amount" => amount, "currency" => currency}), do: given({currency, amount})
  defp given(%{amount: amount, currency: currency}), do: given({currency, amount})
  defp given(_no_money), do: :no_money

  @doc """
  The amount of `value` in `currency`: a number, or text with a point in every language. Raises for what is no amount. Nothing
  a person typed comes here (`read/3`).

      Amount.of("USD", "19.99")   #=> Money.new(:USD, "19.99")
  """
  @spec of(String.t() | atom(), integer() | Decimal.t() | String.t()) :: Money.t()
  def of(currency, value) do
    case cast_input({currency, value}, []) do
      {:ok, %Money{} = money} ->
        money

      {:error, message: sentence} ->
        raise ArgumentError, "#{inspect(value)} #{currency}: #{sentence}"
    end
  end

  @doc """
  Which of two amounts of one currency is the larger: `:lt`, `:eq` or `:gt`, by their worth, so `10` and `10.00` are equal.
  Two currencies raise. With it `Amount` orders a list:

      Enum.min_by(variants, & &1.price, Amount)
      Enum.sort_by(variants, & &1.price, {:desc, Amount})

  `<`, `==`, `max/2` and a match on an amount compare the structs, say nothing and are wrong: `Money.new(:USD, 9) <
  Money.new(:USD, 10)` is false.
  """
  @spec compare(Money.t(), Money.t()) :: :lt | :eq | :gt
  def compare(%Money{} = one, %Money{} = other), do: Money.compare!(one, other)

  @doc "Whether two amounts are the same, where one or both may be nothing. Two of different currencies are not."
  @spec same?(Money.t() | nil, Money.t() | nil) :: boolean()
  def same?(%Money{} = one, %Money{} = other), do: Money.equal?(one, other)
  def same?(one, other), do: is_nil(one) and is_nil(other)

  @doc "What the units of things cost together, `{price, units}` each, all of one currency."
  @spec sum([{Money.t(), non_neg_integer()}, ...]) :: Money.t()
  def sum([_one | _more] = priced) do
    priced
    |> Enum.map(fn {price, units} -> Money.mult!(price, units) end)
    |> Enum.reduce(&Money.add!/2)
  end

  @doc "What amounts come to together: nothing in `currency` when there are none."
  @spec total([Money.t()], String.t() | atom()) :: Money.t()
  def total(amounts, currency), do: Enum.reduce(amounts, of(currency, 0), &Money.add!/2)

  @doc "What is left of `one` once `other` is taken off it, never below nothing."
  @spec left(Money.t(), Money.t()) :: Money.t()
  def left(%Money{currency: currency} = one, %Money{} = other) do
    rest = Money.sub!(one, other)
    if Money.negative?(rest), do: of(currency, 0), else: rest
  end

  @doc "The smallest amount above nothing that `currency` has: a cent, a yen, a fils."
  @spec least(String.t() | atom()) :: Money.t()
  def least(currency), do: of(currency, Decimal.new(1, 1, -places(currency)))

  @doc """
  The amount as a rule or another record keeps it in JSON, `%{"amount" => "40.00", "currency" => "USD"}`, and `held/1` reads
  it again, or answers nil for what is no amount.
  """
  @spec kept(Money.t()) :: %{String.t() => String.t()}
  def kept(%Money{currency: currency} = money),
    do: %{"amount" => plain(money), "currency" => to_string(currency)}

  @doc """
  What `kept/1` keeps, as the validator of a guarded_struct whose map goes into a JSON column:
  `validator: {MishkaCommerce.Amount, :kept_field}`. It takes whatever the type takes.
  """
  @spec kept_field(atom(), term()) ::
          {:ok, atom(), %{String.t() => String.t()} | nil} | {:error, atom(), String.t()}
  def kept_field(name, value) do
    case PayMoney.signed_field(name, given(value)) do
      {:ok, ^name, %Money{} = money} -> {:ok, name, kept(money)}
      nothing_or_wrong -> nothing_or_wrong
    end
  end

  @doc "What `kept/1` keeps, as an amount."
  @spec held(term()) :: Money.t() | nil
  def held(value) do
    case cast_input(value, []) do
      {:ok, money} -> money
      {:error, _no_amount} -> nil
    end
  end

  @doc """
  The amount with the places of its currency (ISO 4217), half a unit rounded away from zero. Once per line, never on a sum of parts.
  The library's own rounding leaves out decimals that people leave out by habit (`HUF 1,250.50` would be 1,251), and those are charged.

      :USD |> Money.new(Decimal.new("1.645")) |> Amount.round()
      #=> Money.new(:USD, "1.65")
  """
  @spec round(Money.t()) :: Money.t()
  def round(%Money{} = money),
    do: %Money{} = Money.round(money, currency_digits: :iso, rounding_mode: :half_up)

  @doc """
  `percent` hundredths of the amount, rounded.

      :USD |> Money.new(Decimal.new("19.99")) |> Amount.percent("8.25")
      #=> Money.new(:USD, "1.65")
  """
  @spec percent(Money.t(), exact()) :: Money.t()
  def percent(%Money{} = money, percent) do
    money
    |> Money.mult!(percent |> Decimal.new() |> Decimal.div(100))
    |> round()
  end

  @doc """
  The amount shared over lines by `weights`: whole numbers, or amounts of one currency. The parts always add up to it, and
  which line gets the odd cent is `Money.spread/2`'s to say. Weights that are all zero share it evenly.

      Amount.share(Money.new(:USD, 10), [1, 1, 1])
      #=> [Money.new(:USD, "3.33"), Money.new(:USD, "3.34"), Money.new(:USD, "3.33")]

  A discount no larger than the lines it comes off never takes more from one than the line has.
  """
  @spec share(Money.t(), [non_neg_integer() | Money.t(), ...]) :: [Money.t()]
  def share(%Money{} = money, [_ | _] = weights) do
    portions = if Enum.all?(weights, &nothing?/1), do: length(weights), else: weights

    case money |> round() |> Money.spread(portions, currency_digits: :iso) do
      [_ | _] = parts -> parts
      {:error, {exception, message}} -> raise exception, message
    end
  end

  defp nothing?(%Money{} = weight), do: Money.zero?(weight)
  defp nothing?(weight), do: weight == 0

  @doc """
  The amount for a person, in their language: `$19.99`, `19,99 $`. `opts` are `MishkaCmsCore.Localized.number/2`'s.

  It has every decimal the currency has, also where a language leaves them out by habit (`HUF 1,250.50`), since that is
  what is charged. A `Money` is never put into a template or a text bare.
  """
  @spec words(Money.t(), keyword()) :: String.t()
  def words(%Money{amount: amount, currency: currency}, opts \\ []) do
    as_charged = [currency: currency, fractional_digits: places(currency)]
    Localized.number(amount, Keyword.merge(opts, as_charged))
  end

  @doc "The amount for a file or another program, the same in every language: `1250.50`."
  @spec plain(Money.t()) :: String.t()
  def plain(%Money{} = money),
    do: money |> round() |> Map.fetch!(:amount) |> Decimal.to_string(:normal)

  @doc """
  The amount as it stands in a box: the digits and the language's decimal mark, with no sign of the currency and no
  grouping. `1234,50` in German.
  """
  @spec typed(Money.t()) :: String.t()
  def typed(%Money{} = money) do
    {decimal, _group} = TypedNumber.marks()

    money |> plain() |> String.replace(".", decimal)
  end

  @doc """
  The amount a person meant by `text`, typed as they write money, with or without the grouping, the currency's sign or code
  and spaces. `opts` are `MishkaCommerce.Helpers.TypedNumber.read/2`'s.

      Amount.read("$1,234.50", "USD")   #=> {:ok, Money.new(:USD, "1234.50")}
      Amount.read("1234,5", "USD")      #=> {:ok, Money.new(:USD, "1234.50")}
      Amount.read("1.234", "USD")       #=> {:error, :too_many_decimals}
      Amount.read("1.250", "KWD")       #=> {:ok, Money.new(:KWD, "1.250")}
  """
  @spec read(String.t(), String.t(), keyword()) ::
          {:ok, Money.t()} | {:error, TypedNumber.unreadable()}
  def read(text, currency, opts \\ []) when is_binary(text) do
    {:ok, known} = Localize.Currency.currency_for_code(currency)
    signs = Enum.filter([known.symbol, known.narrow_symbol, currency], &is_binary/1)

    with {:ok, number} <-
           TypedNumber.read(
             text,
             [signs: signs, decimals: places(currency), most: @readable] ++ opts
           ) do
      money = currency |> Money.new(number) |> round()
      {:ok, money}
    end
  end

  @doc "How many decimals `currency` has: 2 for USD, 0 for JPY, 3 for KWD."
  @spec places(String.t() | atom()) :: non_neg_integer()
  def places(currency) do
    {:ok, known} = Money.Currency.currency_for_code(currency)
    known.iso_digits
  end
end
