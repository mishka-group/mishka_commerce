# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Dispute do
  @moduledoc """
  A payment a buyer's bank asks back, as the provider tells it: the `:dispute` kind of
  `MishkaPay.Ash.Resource`. Only a provider with disputes has any.

  A row is written only from the provider's word. `:submit_evidence` answers the bank and `:accept` gives the
  money back; both need `admin:dashboard:commerce:payment` and are final.

  A write is announced as `commerce:dispute:created|updated`, for one site too, and on the `payments` topic.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [MishkaPay.Ash.Resource],
    fragments: [MishkaCommerce.Resources.Fragments.PaymentPolicies]

  alias MishkaCommerce.Pay.Changes.OwnTenant
  alias MishkaCommerce.Pay.Tenant
  alias MishkaPay.Ash.Dispute.Sync
  alias MishkaPay.Ash.Resource.Kinds

  @kept [:provider, :provider_id, :tenant]
  @synced for {name, _type, _opts} <- Kinds.attributes(:dispute), name not in @kept, do: name
  @open [:warning_needs_response, :warning_under_review, :needs_response, :under_review]

  postgres do
    table "mishka_commerce_disputes"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end

    custom_indexes do
      index [:site_id, :provider_created_at]
      index [:site_id, :payment_id]
    end
  end

  mishka_pay do
    kind :dispute
    actions([:sync, :submit_evidence, :accept])
    code_interface?(false)
  end

  actions do
    read :read do
      description "The store's disputes."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :open do
      description "The disputes of real money that are not decided yet."
      pagination offset?: true, required?: false, countable: true
      filter expr(key_set == :live and status in ^@open)
    end

    create :sync do
      description "Reads the dispute from its provider and writes it as it is now."
      accept []
      upsert? true
      upsert_identity :provider_dispute
      upsert_fields @synced
      upsert_condition expr(synced_at <= upsert_conflict(:synced_at))
      argument :provider, :string, allow_nil?: false
      argument :dispute_id, :string, allow_nil?: false
      argument :tenant, :string, allow_nil?: false
      change OwnTenant
      change {Sync, operation: :sync, announce?: true}
    end

    update :system_link_order do
      description "Says which order the dispute is about."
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

    publish_all :create, ["dispute", [nil, :site_id], "created"]
    publish_all :create, ["area", "payments", "changed"]
    publish_all :update, ["dispute", [nil, :site_id], "updated"]
    publish_all :update, ["area", "payments", "changed"]
  end

  multitenancy do
    parse_attribute {Tenant, :site_id, []}
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :order_id, :uuid do
      public? true
      description "The order whose payment it is about."
    end

    attribute :key_set, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:test, :live]
      description "The set of keys of its payment."
    end
  end
end
