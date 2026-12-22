# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.TaxRequest do
  @moduledoc """
  What a tax service is asked (`MishkaCommerce.Plugin.TaxService`): the lines of one cart, where it is sent and
  what the delivery costs. Every amount is of the store's currency, after the discounts, and the total of the
  line and not of one piece.
  """

  use GuardedStruct

  alias MishkaCommerce.Money

  guardedstruct authorized_fields: true do
    field :site_id, String.t(), enforce: true, derives: "validate(not_nil_value, string)"
    field :currency, String.t(), enforce: true, derives: "validate(not_nil_value, string)"
    field :in_prices, boolean(), enforce: true, doc: "Whether the amounts hold the tax already."
    field :address, map(), enforce: true, derives: "validate(not_nil_value, map)"
    field :delivery, struct(), struct: Money, doc: "What is taxed of the delivery, nil for none."

    sub_field :lines, list(struct()), structs: true do
      field :reference, String.t(), enforce: true, derives: "validate(string, not_empty)"
      field :amount, struct(), enforce: true, struct: Money
      field :quantity, integer(), enforce: true, derives: "validate(integer, min_len=1)"
      field :tax_code, String.t(), derives: "validate(optional=[string])"
    end
  end

  @doc false
  def main_validator(%{lines: lines, currency: currency} = given) when is_list(lines) do
    amounts = [given[:delivery] | Enum.map(lines, &amount/1)]

    cond do
      Enum.uniq_by(lines, &reference/1) != lines -> wrong("each line has a reference of its own")
      Enum.any?(amounts, &below?/1) -> wrong("no amount is below zero")
      Enum.any?(amounts, &other?(&1, currency)) -> wrong("every amount is of one currency")
      true -> {:ok, given}
    end
  end

  def main_validator(_no_list), do: wrong("a list of lines")

  defp reference(line), do: if(is_map(line), do: line[:reference])
  defp amount(line), do: if(is_map(line), do: line[:amount])

  defp below?(amount), do: match?(%{minor: minor} when is_integer(minor) and minor < 0, amount)
  defp other?(amount, currency), do: match?(%{currency: other} when other != currency, amount)

  defp wrong(message), do: {:error, [%{field: :lines, action: :main_validator, message: message}]}
end
