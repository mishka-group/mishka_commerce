# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Money do
  @moduledoc """
  An amount of money: a whole number of the currency's smallest unit (`1999` US cents, `500` yen,
  `1250` Kuwaiti fils) and its ISO 4217 code (ADR 0004). Rows keep the two as `<name>_minor` and
  `currency`; every sum runs here, so a rounding is written once.

      {:ok, price} = Money.new(1999, "USD")
      price |> Money.times(3) |> Money.format()
      #=> "$59.97"

  An amount may be below zero (a correction, a credit). Rounding is **half up, away from zero**: 0.5
  becomes 1 and -0.5 becomes -1, so a refund takes back what the sale rounded. Two amounts of
  different currencies are never added: that is a mistake in the code and raises a
  `FunctionClauseError`.

  mishka_pay counts in ex_money's `Money`, which only leaves and enters here (`to_pay/1`,
  `from_pay/1`), and no float is ever taken.
  """

  use GuardedStruct

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.TypedNumber
  alias MishkaPay.Money, as: PayMoney

  guardedstruct enforce: true do
    field :minor, integer(), derives: "validate(integer)"
    field :currency, String.t(), validator: {__MODULE__, :currency_field}
  end

  @typedoc "A number of a rate or a percent: whole, exact, or as text (`\"8.25\"`)."
  @type exact :: integer() | Decimal.t() | String.t()

  @doc "Money of `minor` units of `currency`, or the error naming the field that is wrong."
  @spec new(integer(), String.t()) :: {:ok, t()} | {:error, term()}
  def new(minor, currency), do: builder(%{minor: minor, currency: currency})

  @doc "Nothing, in `currency`."
  @spec zero(String.t()) :: {:ok, t()} | {:error, term()}
  def zero(currency), do: new(0, currency)

  @doc "The sum of two amounts of one currency."
  @spec add(t(), t()) :: t()
  def add(%__MODULE__{currency: currency} = one, %__MODULE__{currency: currency} = other),
    do: %{one | minor: one.minor + other.minor}

  @doc "The first amount less the second, of one currency."
  @spec subtract(t(), t()) :: t()
  def subtract(one, other), do: add(one, times(other, -1))

  @doc "The amount a whole number of times: a price and a quantity."
  @spec times(t(), integer()) :: t()
  def times(%__MODULE__{} = money, quantity) when is_integer(quantity),
    do: %{money | minor: money.minor * quantity}

  @doc """
  `percent` hundredths of the amount, rounded half up.

      {:ok, sum} = Money.new(1999, "USD")
      Money.percent(sum, "8.25").minor
      #=> 165
  """
  @spec percent(t(), exact()) :: t()
  def percent(%__MODULE__{} = money, percent) do
    minor =
      percent |> Decimal.new() |> Decimal.mult(money.minor) |> Decimal.div(100) |> round_half_up()

    %{money | minor: minor}
  end

  @doc """
  The amount split by `weights`, with nothing lost and nothing made: the parts always add up to it.
  Each part is rounded down, and the units left over go to the parts that lost most (the largest
  remainder), the earlier one first when two lost the same. Weights that are all zero split it
  evenly.

      {:ok, discount} = Money.new(1000, "USD")
      discount |> Money.allocate([1, 1, 1]) |> Enum.map(& &1.minor)
      #=> [334, 333, 333]
  """
  @spec allocate(t(), [non_neg_integer(), ...]) :: [t()]
  def allocate(%__MODULE__{minor: minor} = money, [_ | _] = weights) do
    minor
    |> abs()
    |> shares(weighted(weights))
    |> Enum.map(&%{money | minor: sign(minor) * &1})
  end

  defp weighted(weights) do
    case Enum.sum(weights) do
      0 -> {Enum.map(weights, fn _zero -> 1 end), length(weights)}
      sum -> {weights, sum}
    end
  end

  defp shares(size, {weights, sum}) do
    parts = Enum.map(weights, &{div(size * &1, sum), rem(size * &1, sum)})
    left = Enum.reduce(parts, size, fn {share, _lost}, left -> left - share end)

    takers =
      parts
      |> Enum.with_index()
      |> Enum.sort_by(fn {{_share, lost}, index} -> {-lost, index} end)
      |> Enum.take(left)
      |> MapSet.new(fn {_part, index} -> index end)

    parts
    |> Enum.with_index()
    |> Enum.map(fn {{share, _lost}, index} ->
      share + if(MapSet.member?(takers, index), do: 1, else: 0)
    end)
  end

  defp sign(minor) when minor < 0, do: -1
  defp sign(_minor), do: 1

  @doc """
  The amount in `currency`, at `rate` of it for one of its own, rounded half up to the units of
  `currency`.

      {:ok, price} = Money.new(1000, "USD")
      {:ok, yen} = Money.convert(price, "149.5", "JPY")
      yen.minor
      #=> 1495
  """
  @spec convert(t(), exact(), String.t()) :: {:ok, t()} | {:error, term()}
  def convert(%__MODULE__{} = money, rate, currency) do
    with {:ok, target} <- zero(currency) do
      minor =
        money
        |> amount()
        |> Decimal.mult(Decimal.new(rate))
        |> Decimal.mult(Integer.pow(10, digits(target.currency)))
        |> round_half_up()

      {:ok, %{target | minor: minor}}
    end
  end

  @doc "The amount as mishka_pay takes it. Below zero is refused, as a payment has none."
  @spec to_pay(t()) :: {:ok, Money.t()} | {:error, term()}
  def to_pay(%__MODULE__{minor: minor, currency: currency}),
    do: PayMoney.from_minor(minor, currency)

  @doc "The amount mishka_pay gives."
  @spec from_pay(Money.t()) :: t()
  def from_pay(%Money{currency: currency} = money),
    do: struct!(__MODULE__, minor: PayMoney.to_minor(money), currency: to_string(currency))

  @doc "The amount as `MishkaCommerce.Amount` has it, below zero too. It goes with this module."
  @spec now(t()) :: Money.t()
  def now(%__MODULE__{currency: currency} = money), do: Amount.of(currency, amount(money))

  @doc "So many of the smallest units of `currency` as `MishkaCommerce.Amount` has them. It goes with this module."
  @spec at(integer(), String.t()) :: Money.t()
  def at(minor, currency) do
    {:ok, old} = new(minor, currency)
    now(old)
  end

  @doc """
  The amount written in the reader's language: `$19.99`, `19,99 $`. `opts` are
  `MishkaCmsCore.Localized.number/2`'s. It has every decimal the currency has (`digits/1`), also where the language leaves them out
  by habit: `HUF 1,250.50`, since that is what is charged and what the lines of an order add up to.
  """
  @spec format(t() | Money.t(), keyword()) :: String.t()
  def format(money, opts \\ [])
  def format(%Money{} = money, opts), do: Amount.words(money, opts)

  def format(%__MODULE__{currency: currency} = money, opts) do
    as_charged = [currency: currency, fractional_digits: digits(currency)]
    money |> amount() |> Localized.number(Keyword.merge(opts, as_charged))
  end

  @doc "The amount for a file or another program, the same in every language: `1250.50`."
  @spec plain(t()) :: String.t()
  def plain(%__MODULE__{currency: currency} = money),
    do: money |> amount() |> Decimal.round(digits(currency)) |> Decimal.to_string(:normal)

  @doc """
  The amount as it is typed in a box: the digits and the language's decimal mark, with no sign of the
  currency and no grouping. `1234.50` for `$1,234.50`.
  """
  @spec typed(t()) :: String.t()
  def typed(%__MODULE__{} = money) do
    {decimal, _group} = TypedNumber.marks()
    money |> plain() |> String.replace(".", decimal)
  end

  @doc """
  The smallest units a person meant by `text`, typed as they write money, with or without the grouping, the
  currency's sign or code and spaces (`MishkaCommerce.Helpers.TypedNumber.read/2`).

      Money.parse("$1,234.50", "USD")   #=> {:ok, 123_450}
      Money.parse("1234,5", "USD")      #=> {:ok, 123_450}
      Money.parse("1.234", "USD")       #=> {:error, :too_many_decimals}
      Money.parse("1.250", "KWD")       #=> {:ok, 1_250}
  """
  @spec parse(String.t(), String.t(), keyword()) ::
          {:ok, non_neg_integer()} | {:error, TypedNumber.unreadable()}
  def parse(text, currency, opts \\ []) when is_binary(text) do
    {:ok, known} = Localize.Currency.currency_for_code(currency)
    signs = Enum.filter([known.symbol, known.narrow_symbol, currency], &is_binary/1)
    digits = digits(currency)

    with {:ok, number} <- TypedNumber.read(text, [signs: signs, decimals: digits] ++ opts) do
      minor = number |> Decimal.mult(Integer.pow(10, digits)) |> Decimal.to_integer()
      {:ok, minor}
    end
  end

  @doc "The amount as a number of whole units: 19.99."
  @spec amount(t()) :: Decimal.t()
  def amount(%__MODULE__{minor: minor, currency: currency}) do
    minor |> Decimal.new() |> Decimal.div(Integer.pow(10, digits(currency)))
  end

  @doc "How many decimal places `currency` has: 2 for USD, 0 for JPY, 3 for KWD."
  @spec digits(String.t()) :: non_neg_integer()
  def digits(currency) do
    {:ok, one} = PayMoney.new(1, currency)
    one |> PayMoney.to_minor() |> Integer.digits() |> length() |> Kernel.-(1)
  end

  @doc "What people call `currency` in the reader's language: \"US dollar\" for USD."
  @spec currency_name(String.t()) :: String.t()
  def currency_name(currency) do
    case Localize.Currency.currency_for_code(currency) do
      {:ok, %{count: %{one: name}}} -> name
      {:ok, %{name: name}} -> name
      {:error, _unknown} -> currency
    end
  end

  @doc "A guarded_struct validator: an ISO 4217 code, kept as text in capitals."
  @spec currency_field(atom(), term()) :: {:ok, atom(), String.t()} | {:error, atom(), String.t()}
  def currency_field(field, code) when is_binary(code) do
    with {:ok, ^field, known} <- PayMoney.currency_field(field, code),
         do: {:ok, field, to_string(known)}
  end

  def currency_field(field, _not_text), do: PayMoney.currency_field(field, "")

  defp round_half_up(decimal), do: decimal |> Decimal.round(0, :half_up) |> Decimal.to_integer()
end
