# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.ProductKind.Line do
  @moduledoc """
  A line of an order as a product kind is given it. `id` is the reference everything about the line is
  idempotent on.
  """

  use GuardedStruct

  alias MishkaCommerce.Plugin.ProductKind.Sold

  guardedstruct do
    field :id, String.t(), enforce: true, doc: "The order line's id."
    field :site_id, String.t(), enforce: true
    field :order_id, String.t(), enforce: true
    field :order_number, String.t(), doc: "The number the buyer knows the order by."
    field :sold, Sold.t(), enforce: true, doc: "What was bought, as it was then."

    field :quantity, pos_integer(),
      enforce: true,
      derives: "validate(integer, min_len=1)",
      doc: "How many were bought."

    field :ref, String.t(), doc: "What `fulfil/2` answered, nil before it did."
    field :paid_at, DateTime.t()
  end
end
