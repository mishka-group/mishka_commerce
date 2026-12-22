# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Offered do
  @moduledoc "What may count for a cart: the store's automatic discounts, the code that was typed, and the store's switch."

  use GuardedStruct

  guardedstruct do
    field :automatic, list(struct()), default: []

    field :code, any(),
      doc:
        "The `Offer` of the typed code, `:unknown` for one the store has not, `:slow_down` after too many wrong ones, `:guarded` for a stranger while the store has had too many, nil for none."

    field :with_free_delivery, boolean(),
      default: true,
      doc: "Whether a cart with free delivery still takes a code."
  end
end
