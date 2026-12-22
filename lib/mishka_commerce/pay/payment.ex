# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Payment do
  @moduledoc """
  A payment of a store, as its provider tells it: the `:payment` kind of `MishkaPay.Ash.Resource`, with the
  order and the cart it is for, the `key_set` it was made with and what the provider took for it.

  A row is written only from the provider's word. `:sync` reads the payment again and writes it, so an event
  that comes twice or late changes nothing; it is the system's, and `MishkaCommerce.Pay.Changes.OwnTenant`
  keeps it in the store its keys are of. No person writes a row by hand.

  `:mark_paid` and `:cancel` are for a payment a person settles (cash on delivery, a bank transfer, paid at
  pickup). They need `admin:dashboard:commerce:payment`, say who did it by the actor's id, and are final. They
  exist with the release of mishka_pay that has such payments.

  Each later call for a payment, a refund too, uses the keys of `tenant`, the set it was made with. So a store
  that goes from test to live, or leaves a provider, still gives money back for what was paid before.

  The buyer's email and name and the card are `sensitive?`, and the resource joins no event log (ADR 0012).
  The amounts are mishka_pay's; `MishkaCommerce.Money.from_pay/1` of `:money` is what an order counts in.

  ## Real time

  A write is announced as `commerce:payment:created|updated`, for one site too, and on the `payments` topic.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [MishkaPay.Ash.Resource],
    fragments: [MishkaCommerce.Resources.Fragments.PaymentPolicies]

  alias MishkaCommerce.Pay.Changes.{OwnTenant, ProviderFacts}
  alias MishkaCommerce.Pay.Tenant
  alias MishkaPay.Ash.Payment.Sync
  alias MishkaPay.Ash.Resource.Kinds

  @kept [:provider, :provider_id, :tenant]
  @synced for {name, _type, _opts} <- Kinds.attributes(:payment), name not in @kept, do: name
  @facts [:way, :fee_minor, :risk_level, :cart_id]

  # The two a person settles a payment with are newer than mishka_pay 0.0.4.
  @actions Enum.filter(
             [:sync, :resync, :mark_paid, :cancel],
             &(&1 in Kinds.action_names(:payment))
           )

  postgres do
    table "mishka_commerce_payments"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end

    custom_indexes do
      index [:site_id, :provider_created_at]
      index [:site_id, :order_id]
      index [:site_id, :cart_id]
    end
  end

  mishka_pay do
    kind :payment
    actions(@actions -- [:resync])
    code_interface?(false)
  end

  actions do
    read :read do
      description "The store's payments."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :sync do
      description "Reads the payment from its provider and writes it as it is now."
      accept []
      upsert? true
      upsert_identity :provider_payment
      upsert_fields @synced ++ @facts
      upsert_condition expr(synced_at <= upsert_conflict(:synced_at))
      argument :provider, :string, allow_nil?: false
      argument :payment_id, :string, allow_nil?: false
      argument :tenant, :string, allow_nil?: false
      change OwnTenant
      change {Sync, announce?: true}
      change ProviderFacts
    end

    update :system_link_order do
      description "Says which order the payment is for, once the order is placed."
      accept [:order_id]
    end
  end

  policies do
    policy action([:sync, :system_link_order]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["payment", [nil, :site_id], "created"]
    publish_all :create, ["area", "payments", "changed"]
    publish_all :update, ["payment", [nil, :site_id], "updated"]
    publish_all :update, ["area", "payments", "changed"]
  end

  multitenancy do
    parse_attribute {Tenant, :site_id, []}
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :order_id, :uuid do
      public? true
      description "The order it pays for, once the order is placed."
    end

    attribute :cart_id, :uuid do
      public? true
      description "The cart its checkout was started for."
    end

    attribute :key_set, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:test, :live]
      description "The set of keys it was made with. A `:test` one is no sale."
    end

    attribute :way, :string do
      public? true
      constraints max_length: 60
      description "How it was paid, in the provider's word: `card`, `cash_on_delivery`."
    end

    attribute :fee_minor, :integer do
      public? true
      description "What the provider took for it, in the smallest unit of the payment's currency."
    end

    attribute :risk_level, :string do
      public? true
      constraints max_length: 40
      description "How risky the provider found it, in its word. Nothing when it does not say."
    end

    attribute :customer_email, :string, public?: true, writable?: false, sensitive?: true
    attribute :customer_name, :string, public?: true, writable?: false, sensitive?: true
  end
end
