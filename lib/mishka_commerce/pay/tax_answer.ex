# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.TaxAnswer do
  @moduledoc """
  The tax of a cart (`MishkaCommerce.Pay.Tax.calculate/3`), kept in its snapshot and copied to the order. The
  amounts are whole numbers of the currency's smallest unit. `lines` has the tax of each line,
  under the reference it was asked with (`of_line/2`).
  With `in_prices` the tax is part of what the lines cost already; without it, it is added.
  """

  use GuardedStruct

  guardedstruct authorized_fields: true do
    field :site_id, String.t(), enforce: true, derives: "validate(not_nil_value, string)"

    field :cart_id, String.t(),
      doc: "The cart it was counted for. Only a checkout of that cart takes it."

    field :service, String.t(), doc: "The key of the plugin that counted, nil when nobody did."
    field :ref, String.t(), doc: "What the service calls it."
    field :provider, String.t(), doc: "Whose tax service, when a payment provider's."
    field :key_set, atom(), doc: "With which set of keys."
    field :currency, String.t(), enforce: true, derives: "validate(not_nil_value, string)"
    field :in_prices, boolean(), enforce: true

    field :tax_minor, integer(),
      enforce: true,
      derives: "validate(not_nil_value, integer, min_len=0)"

    field :delivery_minor, integer(),
      default: 0,
      derives: "validate(not_nil_value, integer, min_len=0)"

    sub_field :lines, [struct()], structs: true, authorized_fields: true, default: [] do
      field :reference, String.t(), enforce: true, derives: "validate(not_nil_value, string)"

      field :tax_minor, integer(),
        enforce: true,
        derives: "validate(not_nil_value, integer, min_len=0)"
    end

    field :free, boolean(), default: false, doc: "Whether the buyer pays no tax at all."
    field :hash, String.t(), doc: "What it was asked, so the same cart asks once."

    field :basis, String.t(),
      doc: "What decided it beside the cart (`MishkaCommerce.Pay.Tax.holds?/3`)."

    field :expires_at, DateTime.t(),
      doc: "Until when it may be used. One with no end is never used again."
  end

  @doc "The tax of the line `reference`, 0 for one the answer does not have."
  @spec of_line(t(), String.t()) :: non_neg_integer()
  def of_line(%__MODULE__{lines: lines}, reference) do
    Enum.find_value(lines, 0, &(&1.reference == reference && &1.tax_minor))
  end
end
