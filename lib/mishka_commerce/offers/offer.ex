# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Offer do
  @moduledoc """
  A discount with what is known of the buyer, ready to be judged by `MishkaCommerce.Offers.Apply`, which reads
  nothing more. `MishkaCommerce.Offers.Facts` makes one of a `MishkaCommerce.Offers.Discount`.
  """

  use GuardedStruct

  guardedstruct do
    field :id, String.t(), enforce: true
    field :name, String.t(), enforce: true
    field :kind, String.t(), enforce: true
    field :state, atom(), default: :on, doc: "As the store sees it (`Discount`'s `state`)."
    field :starts_on, struct(), doc: "The first day of one that waits, in the store's time zone."
    field :automatic, boolean(), default: false
    field :code_id, String.t()
    field :code, String.t(), derives: "sanitize(trim)"
    field :percent, integer()
    field :amount, Money.t(), validator: {MishkaPay.Money, :field}
    field :buy_count, integer()
    field :get_count, integer()
    field :data, map(), default: %{}, doc: "What a plugin's kind keeps."
    field :plugin, module(), doc: "The plugin of its kind, nil for a built-in one."

    field :cart_from, Money.t(),
      validator: {MishkaPay.Money, :field},
      doc: "What the items cost together at least. Nothing for any cart."

    field :together, atom(), default: :none
    field :product_ids, list(String.t()), default: []
    field :collection_ids, list(String.t()), default: []

    field :closed, atom(),
      doc:
        "Why this buyer cannot use it: `:not_yours`, `:not_first`, `:used_before`, `:code_used`."

    field :fixed, Money.t(),
      validator: {MishkaPay.Money, :field},
      doc: "What a plugin of `before_apply` made of the amount."

    field :refusal, String.t(), doc: "What a plugin of `before_apply` refused it with."
  end
end
