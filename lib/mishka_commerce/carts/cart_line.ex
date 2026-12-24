# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.CartLine do
  @moduledoc """
  One variant in a cart and how many of it. `price` is what one cost as it was put in, so the buyer is told when it costs something else
  now; what they pay is always worked out anew (`MishkaCommerce.Carts.Pricing`). `name` is what it was called, for a product that is gone.

  Only `MishkaCommerce.Carts` writes it, with its cart locked.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    fragments: [MishkaCommerce.Resources.Fragments.OrderPolicies]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Carts.Cart

  postgres do
    table "mishka_commerce_cart_lines"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :cart, on_delete: :delete
    end

    check_constraints do
      check_constraint :quantity, "cart_line_has_some",
        check: "quantity > 0",
        message: "is at least one"
    end
  end

  actions do
    read :read do
      description "The lines of the store's carts."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :system_put do
      description "Makes the cart hold so many of a variant."
      primary? true
      accept [:cart_id, :variant_id, :quantity, :name, :price, :custom]
      upsert? true
      upsert_identity :one_a_variant
      upsert_fields [:quantity, :updated_at]
    end

    destroy :system_take_out do
      description "Takes a variant out of the cart."
      primary? true
    end
  end

  policies do
    policy action([:system_put, :system_take_out]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :variant_id, :uuid, allow_nil?: false, public?: true
    attribute :quantity, :integer, allow_nil?: false, public?: true, constraints: [min: 1]
    attribute :name, :string, public?: true
    attribute :price, Amount, public?: true

    attribute :custom, :map do
      allow_nil? false
      public? true
      default %{}
    end

    timestamps(public?: true, type: :utc_datetime_usec)
  end

  relationships do
    belongs_to :cart, Cart, allow_nil?: false, attribute_public?: true
  end

  identities do
    identity :one_a_variant, [:cart_id, :variant_id]
  end
end
