# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Part do
  @moduledoc "One discount that counts for a cart, and what it takes off (`MishkaCommerce.Offers.Applied`)."

  use GuardedStruct

  guardedstruct do
    field :discount_id, String.t(), enforce: true
    field :code_id, String.t()
    field :name, String.t(), enforce: true
    field :kind, String.t(), enforce: true
    field :automatic, boolean(), default: false
    field :amount_minor, integer(), default: 0, doc: "Off the items: the sum of `lines`."
    field :delivery_minor, integer(), default: 0, doc: "Off the delivery."
    field :lines, map(), default: %{}, doc: "Off each line, by its id."
    field :fixed_minor, integer(), doc: "What a plugin of `before_apply` made of the amount."
  end
end
