# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Condition do
  @moduledoc """
  One condition of a segment as a seller fills it in, whoever sends it: the form, an import or the API.

      Condition.builder(%{"field" => "tag", "op" => "has", "value" => "Studio", "asks" => tag})

  `asks` is the field as the store has it now (one of `MishkaCommerce.Buyers.SegmentFields.all/1`), a plugin's too: it says
  how one may compare and what kind of value it takes. A key that is none of these is refused.
  """

  use GuardedStruct
  use Gettext, backend: MishkaCmsCore.Gettext

  alias GuardedStruct.Validate

  @values %{
    text: "sanitize(trim) validate(string, not_empty, max_len=200)",
    money: "validate(integer, min_len=0)",
    number: "validate(string, regex=^[0-9]+([.][0-9]{1,2})?\\z)"
  }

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
  defp value?(%{kind: :number}, value) when is_integer(value), do: true

  defp value?(%{kind: kind}, value) when is_map_key(@values, kind),
    do: match?({:ok, _value}, Validate.run(@values[kind], value))

  defp value?(_unknown_kind, _value), do: false
end
