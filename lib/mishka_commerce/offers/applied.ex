# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Applied do
  @moduledoc """
  What a cart costs with its discounts (`MishkaCommerce.Offers.Apply.apply/2`), before tax. `parts` are the
  discounts that count, the automatic one first; `lines` is what comes off each line in all, so
  `Enum.sum(Map.values(applied.lines)) == applied.off_minor`, to the last yen.

  `why_not` says why a typed code does not count. Its `sentence` is for the buyer, `told_staff` for a person
  who may see the discount.
  """

  use GuardedStruct

  guardedstruct do
    field :currency, String.t(), enforce: true
    field :items_minor, integer(), enforce: true
    field :off_minor, integer(), default: 0
    field :lines, map(), default: %{}
    field :delivery_minor, integer(), doc: "What is left to pay for it, nil while unknown."
    field :delivery_off_minor, integer(), default: 0
    field :total_minor, integer(), enforce: true
    field :parts, list(struct()), default: []
    field :why_not, struct()

    field :code_id, String.t(),
      doc: "The typed code by its id, for the cart to keep, once it is said to be one."

    field :cart, struct(), doc: "The cart this is the price of."
    field :plain, struct(), doc: "The same discounts before a plugin changed an amount."
  end
end
