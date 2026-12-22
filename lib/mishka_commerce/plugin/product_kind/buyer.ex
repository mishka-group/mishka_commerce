# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.ProductKind.Buyer do
  @moduledoc "Who bought, as a product kind is told: enough to hand something out, and no more."

  use GuardedStruct

  guardedstruct do
    field :customer_id, String.t(), doc: "Their customer in the store."
    field :user_id, String.t(), doc: "Their account on the site, nil for a guest."
    field :email, String.t(), enforce: true
    field :name, String.t()
    field :language, String.t(), doc: "The language they bought in."
  end
end
