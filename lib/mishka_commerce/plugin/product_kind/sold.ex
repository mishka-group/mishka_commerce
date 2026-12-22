# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.ProductKind.Sold do
  @moduledoc """
  What is sold, as a product kind is asked about it: which variant of which product, and what the kind
  keeps for both. On an order's line it is as it was when it was bought.
  """

  use GuardedStruct

  guardedstruct do
    field :site_id, String.t(), enforce: true, doc: "The store that sells it."
    field :kind, String.t(), enforce: true, doc: "The key of its kind."
    field :product_id, String.t(), enforce: true
    field :variant_id, String.t(), enforce: true
    field :sku, String.t(), enforce: true
    field :name, String.t(), doc: "The product's name, in the buyer's language on a line."
    field :option_values, map(), default: %{}, doc: ~s|`%{"Size" => "250 ml"}`.|

    field :product_data, map(),
      default: %{},
      doc: "What the kind keeps for the product, with text keys."

    field :variant_data, map(),
      default: %{},
      doc: "What the kind keeps for the variant, with text keys."
  end

  @doc "The variant `variant` of `product` as it is now, `name` in the reader's language."
  @spec of(struct(), struct(), String.t() | nil) :: t()
  def of(product, variant, name \\ nil) do
    {:ok, sold} =
      builder(%{
        site_id: product.site_id,
        kind: product.kind,
        product_id: product.id,
        variant_id: variant.id,
        sku: variant.sku,
        name: name,
        option_values: variant.option_values,
        product_data: product.kind_data,
        variant_data: variant.kind_data
      })

    sold
  end
end
