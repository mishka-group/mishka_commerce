# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.CreditNote do
  @moduledoc """
  The paper of money that went back, or was given as store credit: its number, how much and when. The numbers of a store have no gap:
  a number is taken in the transaction that writes its note (`MishkaCommerce.Returns.Noting`), and a note is never changed.

  A test order has none.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Resources.Fragments.ReturnPolicies,
      MishkaCommerce.Orders.Fragments.OfOrder
    ]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Returns.Return

  postgres do
    table "mishka_commerce_credit_notes"

    references do
      reference :return, on_delete: :nilify
    end

    custom_indexes do
      index [:order_id, :inserted_at]
      index [:return_id], where: "return_id IS NOT NULL"
    end

    check_constraints do
      check_constraint :amount, "credit_note_above_zero",
        check: "(amount).amount > 0",
        message: "is more than nothing"
    end
  end

  actions do
    create :system_write do
      primary? true
      accept [:order_id, :return_id, :number, :amount, :kind]
    end

    update :system_of_return do
      description "Says which return the money was for."
      accept [:return_id]
      change filter(expr(is_nil(return_id)))
    end
  end

  policies do
    policy action([:system_write, :system_of_return]) do
      forbid_if always()
    end
  end

  attributes do
    attribute :number, :string, allow_nil?: false, public?: true, constraints: [max_length: 40]
    attribute :amount, Amount, allow_nil?: false, public?: true

    attribute :kind, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:money, :credit]
    end

    create_timestamp :inserted_at, public?: true
  end

  relationships do
    belongs_to :return, Return, attribute_public?: true
  end

  identities do
    identity :number, [:number]
  end
end
