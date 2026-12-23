# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Cart do
  @moduledoc """
  A priced cart as `MishkaCommerce.Offers.Apply` takes it, before tax:

      {:ok, cart} =
        Cart.builder(%{
          currency: "USD",
          delivery: Amount.of("USD", 7),
          lines: [%{id: line.id, unit: Amount.of("USD", 24), quantity: 2, product_id: product.id}]
        })

  Every amount is in the cart's `currency`, or it is no cart.
  """

  use GuardedStruct

  alias MishkaCommerce.Amount

  guardedstruct do
    field :currency, String.t(), enforce: true

    sub_field :lines, list(struct()),
      structs: true,
      default: [],
      doc: "One line of a cart as a discount sees it." do
      field :id, String.t(), enforce: true, doc: "Of the cart's line; the answer names it."

      field :unit, Money.t(),
        enforce: true,
        validator: {MishkaPay.Money, :field},
        doc: "The price of one, before any discount."

      field :quantity, integer(), enforce: true, derives: "validate(integer, min_len=1)"
      field :product_id, String.t()

      field :collection_ids, list(String.t()),
        default: [],
        doc: "The collections the product is in. Left out, `MishkaCommerce.Offers` reads them."
    end

    field :delivery, Money.t(),
      validator: {MishkaPay.Money, :field},
      doc: "What the picked way of delivery costs. Nothing while the buyer has not picked one."

    field :delivery_free, boolean(),
      default: false,
      doc: "Whether the store's own rate is free for this cart already."
  end

  @doc false
  def main_validator(%{currency: currency} = given) do
    amounts = [
      Map.get(given, :delivery) | Enum.map(Map.get(given, :lines) || [], &Map.get(&1, :unit))
    ]

    if Enum.any?(amounts, &another?(Amount.held(&1), currency)),
      do:
        {:error,
         [
           %{
             field: :lines,
             action: :main_validator,
             message: "every amount is in the currency of the cart"
           }
         ]},
      else: {:ok, given}
  end

  def main_validator(given), do: {:ok, given}

  defp another?(%Money{currency: own}, currency), do: to_string(own) != currency
  defp another?(nil, _currency), do: false

  @doc "The cart with its lines, and the collections of each, in one order, so two readings of the same cart are equal."
  @spec sorted(t()) :: t()
  def sorted(%__MODULE__{lines: lines} = cart) do
    lines = Enum.map(lines, &%{&1 | collection_ids: Enum.sort(&1.collection_ids)})
    %{cart | lines: Enum.sort_by(lines, & &1.id)}
  end

  @doc "What the items cost together."
  @spec items(t()) :: Money.t()
  def items(%__MODULE__{lines: lines, currency: currency}),
    do: Amount.sum([{Amount.of(currency, 0), 1} | Enum.map(lines, &{&1.unit, &1.quantity})])
end
