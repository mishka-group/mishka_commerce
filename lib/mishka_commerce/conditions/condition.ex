# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Conditions.Condition do
  @moduledoc """
  One condition of a segment or a collection as a seller fills it in, whoever sends it: the form, an import or the API.

      Condition.builder(%{"field" => "tag", "op" => "has", "value" => "Studio", "asks" => tag})

  `asks` is the field as the store has it now (`c:MishkaCommerce.Conditions.all/1`), a plugin's too: it says how one may
  compare and what kind of value it takes. A key that is none of these is refused.

  An amount is in the field's `currency`, kept as `MishkaCommerce.Amount.kept/1` keeps it, and its `min` and `max` are a `Money`.

  A number is whole unless its field has `decimals`, and is held to the field's `min` and `max` whether it comes as `4` or as
  `"4"`. `number/2` is the one reading of it.
  """

  use GuardedStruct
  use Gettext, backend: MishkaCmsCore.Gettext

  alias GuardedStruct.Validate
  alias MishkaCommerce.Amount

  @text "sanitize(trim) validate(string, not_empty, max_len=200)"

  guardedstruct authorized_fields: true, main_validator: {__MODULE__, :answers} do
    field :asks, map(), enforce: true, doc: "The field as the store has it now."
    field :field, String.t(), enforce: true, derives: "validate(string, not_empty)"
    field :op, String.t(), doc: "The way to compare, nil for a field with one way."
    field :value, any(), doc: "What it is compared with, nil for a field that asks for nothing."
  end

  @doc false
  @spec answers(map()) :: {:ok, map()} | {:error, map()}
  def answers(%{asks: asks} = condition) do
    if op?(asks[:ops] || [], condition[:op]) and value?(asks, condition[:value]),
      do: {:ok, condition},
      else: {:error, %{field: :value, action: :answers, message: "does not fit the field"}}
  end

  def answers(condition), do: {:ok, condition}

  defp op?([], _op), do: true
  defp op?(ops, op), do: List.keymember?(ops, op, 1)

  defp value?(%{kind: :none}, _value), do: true
  defp value?(_asks, nil), do: false
  defp value?(%{kind: :choice, choices: choices}, value), do: List.keymember?(choices, value, 1)

  defp value?(%{kind: :number} = asks, value) do
    case number(asks, value) do
      nil -> false
      number -> within?(asks, number)
    end
  end

  defp value?(%{kind: :text}, value), do: match?({:ok, _value}, Validate.run(@text, value))
  defp value?(%{kind: :money} = asks, value), do: amount?(asks, Amount.held(value))

  defp value?(_unknown_kind, _value), do: false

  defp amount?(%{currency: currency} = asks, %Money{} = amount) do
    to_string(amount.currency) == currency and not Money.negative?(amount) and
      Amount.compare(amount, asks[:min] || amount) != :lt and
      Amount.compare(amount, asks[:max] || amount) != :gt
  end

  defp amount?(_asks, _no_amount), do: false

  defp within?(asks, value),
    do:
      not Decimal.lt?(value, asks[:min] || value) and not Decimal.gt?(value, asks[:max] || value)

  @doc """
  The number a field of the kind `:number` was given, or nil when it is none: an integer, or a `Decimal` for a field with
  `decimals`, so whoever compares with it gets one type.
  """
  @spec number(map(), term()) :: integer() | Decimal.t() | nil
  def number(asks, value) when is_integer(value) and value >= 0,
    do: typed(asks[:decimals] || 0, Decimal.new(value))

  def number(asks, value) when is_binary(value) do
    with true <- value =~ ~r/\A[0-9]{1,15}([.][0-9]{1,2})?\z/,
         {number, ""} <- Decimal.parse(value) do
      typed(asks[:decimals] || 0, number)
    else
      _no_number -> nil
    end
  end

  def number(_asks, _value), do: nil

  defp typed(0, number), do: if(Decimal.integer?(number), do: Decimal.to_integer(number))

  defp typed(decimals, number),
    do: if(Decimal.equal?(number, Decimal.round(number, decimals)), do: number)
end
