# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Cart do
  @moduledoc """
  A priced cart as `MishkaCommerce.Offers.Apply` takes it, before tax:

      {:ok, cart} =
        Cart.builder(%{
          currency: "USD",
          delivery_minor: 700,
          lines: [%{id: line.id, unit_minor: 2400, quantity: 2, product_id: product.id}]
        })

  Amounts are whole numbers of the currency's smallest unit.
  """

  use GuardedStruct

  guardedstruct do
    field :currency, String.t(), enforce: true

    sub_field :lines, list(struct()),
      structs: true,
      default: [],
      doc: "One line of a cart as a discount sees it." do
      field :id, String.t(), enforce: true, doc: "Of the cart's line; the answer names it."

      field :unit_minor, integer(),
        enforce: true,
        derives: "validate(integer, min_len=0)",
        doc: "The price of one, before any discount."

      field :quantity, integer(), enforce: true, derives: "validate(integer, min_len=1)"
      field :product_id, String.t()

      field :collection_ids, list(String.t()),
        default: [],
        doc: "The collections the product is in. Left out, `MishkaCommerce.Offers` reads them."
    end

    field :delivery_minor, integer(),
      derives: "validate(integer, min_len=0)",
      doc: "What the picked way of delivery costs. Nothing while the buyer has not picked one."

    field :delivery_free, boolean(),
      default: false,
      doc: "Whether the store's own rate is free for this cart already."
  end

  @doc "The cart with its lines, and the collections of each, in one order, so two readings of the same cart are equal."
  @spec sorted(t()) :: t()
  def sorted(%__MODULE__{lines: lines} = cart) do
    lines = Enum.map(lines, &%{&1 | collection_ids: Enum.sort(&1.collection_ids)})
    %{cart | lines: Enum.sort_by(lines, & &1.id)}
  end

  @doc "What the items cost together."
  @spec items(t()) :: non_neg_integer()
  def items(%__MODULE__{lines: lines}), do: Enum.sum_by(lines, &(&1.unit_minor * &1.quantity))
end
