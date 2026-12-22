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
    field :lines, list(), enforce: true, validator: {__MODULE__, :lines_field}
    field :delivery, struct(), struct: Money, doc: "What is taxed of the delivery, nil for none."
  end

  @doc false
  def lines_field(field, lines) when is_list(lines) do
    references = for %{reference: reference} when is_binary(reference) <- lines, do: reference
    named? = length(references) == length(lines) and Enum.uniq(references) == references

    case named? and Enum.all?(lines, &line?/1) do
      true -> {:ok, field, lines}
      false -> {:error, field, "each line needs a reference of its own, an amount and a quantity"}
    end
  end

  def lines_field(field, _other), do: {:error, field, "a list of lines"}

  defp line?(%{amount: %Money{minor: minor}, quantity: quantity}),
    do: minor >= 0 and is_integer(quantity) and quantity > 0

  defp line?(_other), do: false
end
