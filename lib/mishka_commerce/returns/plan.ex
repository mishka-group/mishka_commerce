# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Plan do
  @moduledoc """
  How the money of one return is given, decided once and kept on the return before anything moves (`MishkaCommerce.Returns.Settling`):
  how much of which payment, and how much as store credit. Asked again, the same plan is gone on with, so nothing is given twice.

  `credit` is given on the account of the buyer. Of it, `spent_back` is credit the order was paid with, and the rest stands in place
  of money that then never goes back: `kept` says of which payments.
  """

  use GuardedStruct

  alias MishkaCommerce.Amount

  guardedstruct authorized_fields: true do
    for {name, about} <- [
          money: "What goes back the way it was paid.",
          kept: "What the store keeps of a payment, since the buyer got credit for it."
        ] do
      sub_field name, list(struct()),
        structs: true,
        authorized_fields: true,
        default: [],
        doc: about do
        field :payment_id, String.t(), enforce: true, derives: "validate(uuid)"
        field :amount, map(), enforce: true, validator: {Amount, :kept_field}
      end
    end

    field :credit, map(), validator: {Amount, :kept_field}
    field :spent_back, map(), validator: {Amount, :kept_field}
  end

  @doc "The plan a return keeps, or nil while nothing was decided."
  @spec of(map() | nil) :: t() | nil
  def of(nil), do: nil

  def of(kept) do
    {:ok, plan} = builder(kept)
    plan
  end
end
