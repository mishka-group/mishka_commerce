# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.TypedNumber do
  @moduledoc """
  Reads a number the way a person types one: the digits of any script, grouped or not, with the decimal mark
  of their language or of another.

      TypedNumber.read("1,234.50")             #=> {:ok, Decimal.new("1234.50")}
      TypedNumber.read("1234,5")               #=> {:ok, Decimal.new("1234.5")}
      TypedNumber.read("€ 20", signs: ["€"])   #=> {:ok, Decimal.new("20")}
      TypedNumber.read("2.5", decimals: 0)     #=> {:error, :too_many_decimals}

  A comma and a point are read by where they stand, then by the language. With both, the last one is the
  decimal mark. One that comes twice groups. One alone with other than three digits after it is the decimal
  mark. One alone with three digits after it (`1,234`) is what the reader's language makes of it, and after
  a nought (`0.006`) the decimal mark, since no group starts with one.
  """

  @longest 64
  @most 9_999_999_999

  @typedoc """
  Why a text is not a number: it is none, it is below zero, it has too many decimals, or it is larger than
  any price or count.
  """
  @type unreadable :: :not_a_number | :negative | :too_many_decimals | :too_large

  @doc """
  The text of a number box as it stands: what was typed, also when a field kept it as `%{"typed" => text}` beside
  its problem, or the digits of a number. `""` for what no box sends.
  """
  @spec typed(term()) :: String.t()
  def typed(text) when is_binary(text), do: text
  def typed(%{"typed" => text}) when is_binary(text), do: text
  def typed(number) when is_integer(number), do: to_string(number)
  def typed(_hostile), do: ""

  @doc """
  The number `text` says. `opts`:

    * `:signs` - texts that may stand beside it, such as a currency's sign and code (`[]`)
    * `:decimals` - how many decimals it may have (`2`)
    * `:most` - the largest it may be (`9_999_999_999`)
    * `:marks` - the pair `{decimal, group}` in place of the reader's language's
  """
  @spec read(String.t(), keyword()) :: {:ok, Decimal.t()} | {:error, unreadable()}
  def read(text, opts \\ []) when is_binary(text) do
    {decimal, _group} = Keyword.get_lazy(opts, :marks, &marks/0)

    with {:ok, plain} <- plain(text, Keyword.get(opts, :signs, [])),
         {:ok, whole, part} <- split(plain, decimal),
         do: number(whole, String.trim_trailing(part, "0"), opts)
  end

  @doc """
  The reader's decimal and grouping marks. A language whose data is not on this node reads as English, as
  `MishkaCmsCore.Localized` writes it.
  """
  @spec marks() :: {String.t(), String.t()}
  def marks do
    case Localize.Number.Symbol.number_symbols_for(Localize.get_locale()) do
      {:ok, %{latn: %{decimal: %{standard: decimal}, group: %{standard: group}}}} ->
        {decimal, group}

      _no_data ->
        {".", ","}
    end
  end

  defp plain(text, signs) do
    if byte_size(text) <= @longest and String.valid?(text),
      do: text |> latin_digits() |> without(signs) |> signed(),
      else: {:error, :not_a_number}
  end

  defp latin_digits(text), do: Regex.replace(~r/(?![0-9])\p{Nd}/u, text, &latin_digit/1)

  defp latin_digit(digit) do
    case Localize.Number.Parser.parse(digit) do
      {:ok, number} -> to_string(number)
      {:error, _not_a_digit} -> digit
    end
  end

  defp without(text, signs) do
    signs
    |> Enum.reduce(text, &Regex.replace(~r/#{Regex.escape(&1)}/iu, &2, ""))
    |> String.replace(~r/[\s\x{00A0}\x{202F}\x{2009}\x{200E}\x{200F}\x{061C}'’]/u, "")
    |> String.replace("٫", ".")
    |> String.replace("٬", "")
  end

  defp signed(text) do
    cond do
      text =~ ~r/\A[0-9.,]*[0-9][0-9.,]*\z/ -> {:ok, text}
      text =~ ~r/\A[-−(][0-9.,]*[0-9][0-9.,]*\)?\z/u -> {:error, :negative}
      true -> {:error, :not_a_number}
    end
  end

  defp split(plain, decimal) do
    case ~r/[.,]/ |> Regex.scan(plain) |> List.flatten() do
      [] -> {:ok, plain, ""}
      [mark] -> plain |> String.split(mark) |> alone(mark == decimal)
      marks -> several(plain, List.last(marks), Enum.uniq(marks), marks)
    end
  end

  defp alone([whole, part], false) when byte_size(part) == 3 and whole not in ["", "0"],
    do: {:ok, whole <> part, ""}

  defp alone([whole, part], _decimal?), do: {:ok, whole, part}

  defp several(plain, _last, [mark], _marks), do: plain |> String.split(mark) |> grouped("")

  defp several(plain, last, [_group, _last], marks) do
    case Enum.count(marks, &(&1 == last)) do
      1 ->
        [whole, part] = String.split(plain, last)
        whole |> String.split([".", ","]) |> grouped(part)

      _twice ->
        {:error, :not_a_number}
    end
  end

  defp grouped([first | groups], part) do
    if first != "" and Enum.all?(groups, &(byte_size(&1) in 2..3)) and
         byte_size(List.last(groups)) == 3,
       do: {:ok, Enum.join([first | groups]), part},
       else: {:error, :not_a_number}
  end

  defp number(whole, part, opts) do
    number = Decimal.new("0" <> whole <> "." <> part <> "0")

    cond do
      byte_size(part) > Keyword.get(opts, :decimals, 2) -> {:error, :too_many_decimals}
      Decimal.gt?(number, Keyword.get(opts, :most, @most)) -> {:error, :too_large}
      true -> {:ok, Decimal.normalize(number)}
    end
  end
end
