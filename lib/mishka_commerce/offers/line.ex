# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Line do
  @moduledoc "One line of a cart as a discount sees it (`MishkaCommerce.Offers.Cart`)."

  use GuardedStruct

  guardedstruct do
    field :id, String.t(), enforce: true, doc: "Of the cart's line; the answer names it."

    field :unit_minor, integer(),
      enforce: true,
      derives: "validate(integer, min_len=0)",
      doc: "The price of one, before any discount."

    field :quantity, integer(), enforce: true, derives: "validate(integer, min_len=1)"
    field :product_id, String.t()
    field :collection_ids, list(String.t()), default: []
  end
end
