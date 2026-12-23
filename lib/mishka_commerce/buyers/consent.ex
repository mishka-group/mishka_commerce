# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Consent do
  @moduledoc """
  What a customer said yes to: news by email or by text message. One row for each kind, with the proof of the
  yes: when (`at`), where (`source`), and the words they agreed to (`text_shown`). The staff may write one
  down only for a customer who said so, and then the row says who wrote it (`actor_id`).

  Taking it back is one action with nothing to fill in, and keeps the proof of the yes beside when and where
  it was taken back. A new yes replaces both. No row is no yes: nothing is ever sent on a guess.

  A reminder or a newsletter asks `MishkaCommerce.Buyers.agreed?/2`, as it is sent.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    notifiers: [Ash.Notifier.PubSub],
    fragments: [
      MishkaCommerce.Resources.Fragments.CustomerPolicies,
      MishkaCommerce.Buyers.Fragments.OfCustomer
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Buyers.Changes.{Answered, OwnCustomer, StillHere}
  alias MishkaCommerce.Buyers.{Helpers, MoveConsents}
  alias MishkaCommerce.Buyers.Signals.CustomerMerged
  alias MishkaCommerce.Resources.Calculations.DoneBy

  @sources [:checkout, :account, :link, :import, :staff]
  @yes [:agreed, :source, :at, :text_shown, :actor_id, :withdrawn_at, :withdrawn_source]

  postgres do
    table "mishka_commerce_consents"

    references do
      reference :actor, on_delete: :nilify
    end
  end

  actions do
    read :of_kind do
      description "What a customer answered about one kind of news, with who wrote it down."
      get? true
      argument :customer_id, :uuid, allow_nil?: false
      argument :kind, :atom, allow_nil?: false, constraints: [one_of: [:email, :sms]]
      filter expr(customer_id == ^arg(:customer_id) and kind == ^arg(:kind))
      prepare build(load: [:done_by])
    end

    read :my_consents do
      description "What the signed-in buyer said yes to."
    end

    create :give do
      description "Writes down that a customer said yes to the staff."
      primary? true
      accept [:customer_id, :kind]
      upsert? true
      upsert_identity :one_a_kind
      upsert_fields @yes
      validate {TenantContext, require_master: false}
      change StillHere
      change relate_actor(:actor, allow_nil?: true)
      change {Answered, yes: :staff}
    end

    create :my_give do
      description "The signed-in buyer says yes, to the words they were shown."
      accept [:kind, :text_shown]
      upsert? true
      upsert_identity :one_a_kind
      upsert_fields @yes
      validate {TenantContext, require_master: false}
      validate present(:text_shown)
      change OwnCustomer
      change StillHere
      change {Answered, yes: :account}
    end

    create :system_give do
      description "A yes of a checkout or of a file, with the words that were shown."
      accept [:customer_id, :kind, :source, :text_shown]
      upsert? true
      upsert_identity :one_a_kind
      upsert_fields @yes
      validate present(:source)
      validate present(:text_shown)
      change StillHere
      change {Answered, yes: :given}
    end

    update :withdraw do
      description "Takes a yes back for the customer."
      primary? true
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {Answered, no: :staff}
    end

    update :my_withdraw do
      description "The signed-in buyer takes their yes back."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {Answered, no: :account}
    end

    update :system_withdraw do
      description "The link at the foot of an email takes the yes back."
      require_atomic? false
      accept []
      change {Answered, no: :link}
    end

    update :system_move do
      description "Hands the answer to the customer who stays."
      accept [:customer_id]
    end

    destroy :system_drop do
      description "Drops the older of two answers, as their customers become one."
    end

    action :system_follow_merge do
      description "The newest answer of the two customers is the one that counts."
      argument :signal, CustomerMerged, allow_nil?: false
      run MoveConsents
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "customers", "changed"], transform: &Helpers.of_customer/1
    publish_all :update, ["area", "customers", "changed"], transform: &Helpers.of_customer/1
  end

  policies do
    policy action([:my_consents, :my_withdraw]) do
      forbid_unless actor_present()
      authorize_if expr(customer.user_id == ^actor(:id))
    end

    policy action(:my_give) do
      authorize_if actor_present()
    end

    policy action([
             :system_give,
             :system_withdraw,
             :system_move,
             :system_drop,
             :system_follow_merge
           ]) do
      forbid_if always()
    end
  end

  field_policies do
    private_fields :include

    field_policy [:actor_id, :done_by] do
      authorize_if {AccessPermissions,
                    permissions: [
                      "admin:dashboard:commerce:customer",
                      "admin:api:commerce:customer"
                    ]}
    end

    field_policy :* do
      authorize_if always()
    end
  end

  attributes do
    attribute :kind, :atom do
      allow_nil? false
      default :email
      public? true
      constraints one_of: [:email, :sms]
    end

    attribute :agreed, :boolean, allow_nil?: false, default: false, public?: true

    attribute :source, :atom do
      allow_nil? false
      default :staff
      public? true
      constraints one_of: @sources
      description "Where they said yes."
    end

    attribute :at, :utc_datetime_usec do
      allow_nil? false
      default &DateTime.utc_now/0
      public? true
      description "When they said yes."
    end

    attribute :text_shown, :string do
      public? true
      constraints max_length: 500
      description "The words they said yes to, in the language they were shown in."
    end

    attribute :withdrawn_at, :utc_datetime_usec, public?: true

    attribute :withdrawn_source, :atom do
      public? true
      constraints one_of: @sources
    end
  end

  relationships do
    belongs_to :actor, User do
      domain MishkaCmsCore.Accounts
      description "Who of the staff wrote the yes down."
    end
  end

  signals_in do
    from MishkaCommerce.Buyers.Signals do
      on :customer_merged, :system_follow_merge
    end
  end

  calculations do
    calculate :done_by, :term, {DoneBy, of: :actor_id} do
      description "Who of the staff did it, as far as the reader may know. Nobody for a buyer's own act and the system's."
    end
  end

  identities do
    identity :one_a_kind, [:customer_id, :kind]
  end
end
