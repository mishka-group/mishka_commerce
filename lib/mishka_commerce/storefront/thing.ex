# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Thing do
  @moduledoc """
  A variant as a feed tells it (`MishkaCommerce.Plugin.Feed`): plain facts anybody may read, every address whole. A price is a
  number with a dot, `"28.00"`, in the currency the store charges, as a buyer pays it.
  """

  use GuardedStruct

  guardedstruct do
    field :id, String.t(), enforce: true, doc: "The SKU, and the id of a variant with none."
    field :product_id, String.t(), enforce: true

    field :group, String.t(),
      doc: "The same for all the variants of a product, nil for one alone."

    field :title, String.t(), enforce: true
    field :text, String.t(), default: ""
    field :options, map(), default: %{}
    field :link, String.t(), enforce: true
    field :picture, String.t()
    field :price, String.t()
    field :sale_price, String.t()
    field :currency, String.t(), enforce: true
    field :sku, String.t()
    field :barcode, String.t()
    field :there, atom(), enforce: true, doc: "`:in_stock`, `:pre_order` or `:sold_out`."
    field :ship_by, struct(), doc: "The day a product that is sold ahead is sent."
  end
end
