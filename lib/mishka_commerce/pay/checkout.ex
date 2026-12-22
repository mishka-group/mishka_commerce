# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Checkout do
  @moduledoc """
  What a buyer was asked to pay, kept before the provider is asked: which store, which cart and attempt, which
  way, with which set of keys, how much and in which currency. A payment settles an order only against this row
  (`MishkaCommerce.Pay.settle/3`), never against what a caller says.

  Its `id` is the reference the provider keeps and gives back on the payment, so a payment names the one checkout
  it is for. The terms are written once; no action changes them. An attempt asked again gets the same row, and
  one asked with other terms is refused.

  | `state` | means |
  |---|---|
  | `:opening` | written, and the provider has not answered yet |
  | `:open` | the buyer can pay |
  | `:waiting` | an order was placed on it, and a person of the store marks the money received |
  | `:held` | an order was placed on it, and the money is held on the card, not taken |
  | `:settled` | paid in full, for the one order in `order_id` |

  Every write is the system's. A write is announced on the `payments` topic.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    fragments: [MishkaCommerce.Resources.Fragments.PaymentPolicies]

  @terms [:cart_id, :attempt, :way, :provider, :key_set, :total_minor, :currency, :by_hand, :hold]

  postgres do
    table "mishka_commerce_pay_checkouts"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end

    custom_indexes do
      index [:site_id, :order_id]
    end
  end

  actions do
    read :read do
      description "What the store's buyers were asked to pay."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :system_write do
      description "Writes the terms of an attempt, or leaves the ones there are."
      accept @terms
      upsert? true
      upsert_identity :one_per_attempt
      upsert_fields []
    end

    update :system_opened do
      description "The provider opened it."
      accept [:checkout_id]
      change set_attribute(:state, :open)
    end

    update :system_settle do
      description "An order is placed on it, with the payment that is for it."
      accept [:state, :payment_id, :order_id]
    end
  end

  policies do
    policy action([:system_write, :system_opened, :system_settle]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "payments", "changed"]
    publish_all :update, ["area", "payments", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :cart_id, :uuid, allow_nil?: false, public?: true
    attribute :attempt, :integer, allow_nil?: false, public?: true, constraints: [min: 0]

    attribute :way, :string do
      allow_nil? false
      public? true
      constraints max_length: 130
      description "The way to pay, as `MishkaCommerce.Pay.WayInfo` names it: `stripe:card`."
    end

    attribute :provider, :string, allow_nil?: false, public?: true, constraints: [max_length: 60]

    attribute :key_set, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:test, :live]
      description "The set of keys it was opened with. An order of a `:test` one is no sale."
    end

    attribute :total_minor, :integer, allow_nil?: false, public?: true, constraints: [min: 1]
    attribute :currency, :string, allow_nil?: false, public?: true, constraints: [max_length: 3]
    attribute :by_hand, :boolean, allow_nil?: false, public?: true, default: false

    attribute :hold, :boolean do
      allow_nil? false
      public? true
      default false
      description "Whether the money is only held on the card until the order ships."
    end

    attribute :state, :atom do
      allow_nil? false
      public? true
      default :opening
      constraints one_of: [:opening, :open, :waiting, :held, :settled]
    end

    attribute :checkout_id, :string, public?: true, description: "What the provider calls it."
    attribute :payment_id, :uuid, public?: true, description: "The payment that is for it."
    attribute :order_id, :uuid, public?: true, description: "The one order it pays."

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  identities do
    identity :one_per_attempt, [:site_id, :cart_id, :attempt]
    identity :one_per_payment, [:payment_id]
    identity :one_per_order, [:order_id]
  end

  @doc "What the buyer was asked for."
  @spec total(struct()) :: MishkaCommerce.Money.t()
  def total(%__MODULE__{total_minor: minor, currency: currency}) do
    {:ok, money} = MishkaCommerce.Money.new(minor, currency)
    money
  end
end
