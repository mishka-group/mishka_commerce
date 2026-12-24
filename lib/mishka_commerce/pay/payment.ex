# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Payment do
  @moduledoc """
  A payment of a store, as its provider tells it: the `:payment` kind of `MishkaPay.Ash.Resource`, with the
  order it is for, the `key_set` it was made with and what the provider took for it.

  A row is written only from the provider's word. `:sync` reads the payment again and writes it, so an event
  that comes twice or late changes nothing; it is the system's, and `MishkaCommerce.Pay.Changes.OwnTenant`
  keeps it in the store its keys are of. No person writes a row by hand.

  `:mark_paid` and `:cancel` are for a payment a person settles (cash on delivery, a bank transfer, paid at
  pickup). They need `admin:dashboard:commerce:payment`, say who did it by the actor's id, and are final. They
  exist with the release of mishka_pay that has such payments.

  Each later call for a payment, a refund too, uses the keys of `tenant`, the set it was made with. So a store
  that goes from test to live, or leaves a provider, still gives money back for what was paid before.

  The buyer's email and name and the card are `sensitive?`, and the resource joins no event log (ADR 0012).
  The amounts are mishka_pay's; `MishkaCommerce.Pay.amount/1` is what an order counts in.

  ## Money with no order

  Every row is born with a reason to look at it (`needs`), and loses it when an order takes the payment
  (`MishkaCommerce.Pay.settle/3`). The database holds that. `:needs_you` lists what a person has to decide:
  `:accept` lets the order of an older attempt be placed. `:give_back` keeps every order away from it and starts the job
  that sends it back (`MishkaCommerce.Pay.SendingBack`); it moves money, so it asks for the permission "Give money back to
  a buyer" beside the one of this area.

  Money that arrives for an order after it was cancelled is `:order_ended`. `late_order_id` says which order it came for: that
  order does not count it as paid, and nobody can accept it, so it is given back.

  A payment that names no attempt of this store is `:not_from_shop`: it was made elsewhere with the same keys, by
  another store or another copy of this one. Nobody here can accept it or give it back.

  ## Nothing is forgotten

  Every write of the provider's word sets `drive_at`, and the job `:drive` comes back to the row until its money has an
  order that knows of it (`MishkaCommerce.Pay.Driving`). What hears `mishka_pay:payment:changed` only makes it faster.

  `going_back` is what was asked to be given back and by which reference, written before the provider is asked
  (`MishkaCommerce.Pay.Refunding`).

  ## Real time

  A write is announced as `commerce:payment:created|updated`, for one site too, and on the `payments` topic.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [MishkaPay.Ash.Resource, AshOban, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.PaymentPolicies,
      MishkaCommerce.Pay.Fragments.PaymentNeeds
    ]

  import AshOban.Changes.BuiltinChanges, only: [run_oban_trigger: 1]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Pay.Changes.{OwnTenant, ProviderFacts}
  alias MishkaCommerce.Pay.{Report, Tenant, Trouble}
  alias MishkaCommerce.Pay.Validations.ThroughPay
  alias MishkaCommerce.Permissions
  alias MishkaPay.Ash.Payment.Sync
  alias MishkaPay.Ash.Resource.Kinds

  @kept [:provider, :provider_id, :tenant]
  @synced for {name, _type, _opts} <- Kinds.attributes(:payment), name not in @kept, do: name
  @facts [:way, :fee, :risk_level, :drive_at]

  @acceptable [:no_order, :superseded, :closed]
  @reasons @acceptable ++
             [:paid_twice, :another_amount, :another_currency, :another_key_set] ++
             [:another_provider, :not_from_shop, :money_gone, :order_ended]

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
      index [:site_id, :needs]
      index [:site_id, :reference]
      index [:late_order_id], where: "late_order_id IS NOT NULL", all_tenants?: true
    end

    check_constraints do
      check_constraint :needs, "money_has_an_order_or_a_notice",
        check: "needs IS NOT NULL OR order_id IS NOT NULL",
        message: "a payment with no order has a reason to look at it"
    end
  end

  mishka_pay do
    kind :payment
    actions(@actions -- [:resync])
    code_interface?(false)
  end

  oban do
    triggers do
      trigger :drive do
        action :drive
        where expr(not is_nil(drive_at) and drive_at <= now())
        queue :commerce_pay
        scheduler_cron "* * * * *"
        max_attempts 1
        lock_for_update? false
        read_action :to_drive
        use_tenant_from_record? true
        worker_module_name __MODULE__.DriveWorker
        scheduler_module_name __MODULE__.DriveScheduler
      end
    end
  end

  guardedstruct do
    auto_wire true
    field :going_back, :map, struct: MishkaCommerce.Pay.GoingBack
  end

  actions do
    read :to_drive do
      description "The payments of every store the job comes back to."
      multitenancy :allow_global
      pagination keyset?: true, required?: false
    end

    update :drive do
      description "Has the order of this payment written or settled, when it has to be."
      accept []
      require_atomic? false
      transaction? false
      change MishkaCommerce.Pay.Changes.DrivePayment
    end

    update :system_driven do
      description "Says when the job comes back to it, or that it need not."
      accept [:drive_at, :drive_tries]
    end

    update :system_going_back do
      description "Notes what is asked to be given back, before the provider is asked."
      accept [:going_back, :drive_at]
    end

    update :system_credited do
      description "Notes how much of it the store keeps, since the buyer got store credit for it."
      accept [:credited]
    end

    update :system_sent_back do
      description "Says how giving the money back went, and when the job comes back to it."
      accept [:give_back_trouble, :drive_at, :drive_tries]
    end

    update :system_unaccept do
      description "Its order could not be placed, so nobody accepted it."
      accept []
      change filter(expr(is_nil(order_id)))
      change set_attribute(:accepted_at, nil)
      change set_attribute(:accepted_by_id, nil)
    end

    update :system_unlink_order do
      description "The order is paid by another payment, so this one is money with no order."
      accept []
      change set_attribute(:order_id, nil)
      change set_attribute(:needs, :paid_twice)
      change set_attribute(:needs_since, &DateTime.utc_now/0)
    end

    update :system_order_ended do
      description "Its order was cancelled before it came, so it is money with no order that goes back."
      accept [:late_order_id]
      change set_attribute(:order_id, nil)
      change set_attribute(:needs, :order_ended)
      change set_attribute(:needs_since, &DateTime.utc_now/0)
    end

    read :read do
      description "The store's payments."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    action :report, :map do
      description "What the payments of the last 30 days came to, grouped (`MishkaCommerce.Pay.Report`)."
      run fn %{tenant: site_id}, _context -> {:ok, Report.of(site_id)} end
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
      change MishkaCommerce.Pay.Changes.RefundsSeen
    end

    read :needs_you do
      description "Money that came and no order has, and orders whose money is gone. Newest first."
      pagination offset?: true, keyset?: true, required?: false, countable: true
      prepare build(sort: [needs_since: :desc, id: :desc])

      filter expr(
               key_set == :live and
                 (needs == :money_gone or
                    (not is_nil(needs) and needs != :not_from_shop and
                       status in [:paid, :authorized, :partially_refunded] and
                       (needs != :no_order or needs_since < ago(2, :minute))))
             )
    end

    update :accept do
      description "Lets the order of this payment be placed, though its attempt was replaced or ended."
      accept []

      change filter(
               expr(
                 needs in ^@acceptable and status in [:paid, :authorized] and is_nil(order_id) and
                   is_nil(given_back_at)
               )
             )

      validate ThroughPay
      change atomic_update(:accepted_at, expr(accepted_at || now()))
      change set_attribute(:accepted_by_id, actor(:id))
    end

    update :give_back do
      description "Decides that the money goes back, now or once more. The job sends it, once. Final."
      accept []

      change filter(
               expr(
                 needs not in [:not_from_shop, :money_gone] and is_nil(order_id) and
                   status in [:paid, :authorized, :partially_refunded]
               )
             )

      change atomic_update(:given_back_at, expr(given_back_at || now()))
      change atomic_update(:given_back_by_id, expr(given_back_by_id || ^actor(:id)))
      change set_attribute(:give_back_trouble, nil)
      change set_attribute(:drive_at, &DateTime.utc_now/0)
      change set_attribute(:drive_tries, 0)
      change run_oban_trigger(:drive)
    end

    update :put_away do
      description "The person has seen that the money of the order is gone."
      accept []
      change filter(expr(needs == :money_gone and not is_nil(order_id)))
      change set_attribute(:needs, nil)
    end

    update :system_link_order do
      description "Says which order the payment is for, as `MishkaCommerce.Pay.settle/3` decided."
      accept [:order_id]
      change set_attribute(:needs, nil)
    end

    update :system_needs do
      description "Says why a person should look at it."
      accept [:needs]
      change set_attribute(:needs_since, &DateTime.utc_now/0)
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action(:give_back) do
      authorize_if {AccessPermissions, permissions: Permissions.names(:refund)}
    end

    policy action([
             :to_drive,
             :drive,
             :system_driven,
             :system_going_back,
             :system_credited,
             :system_unaccept
           ]) do
      forbid_if always()
    end

    policy action([
             :sync,
             :system_link_order,
             :system_unlink_order,
             :system_order_ended,
             :system_needs,
             :system_sent_back
           ]) do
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

  # A payment a person marks paid or cancels moves without its provider's message.
  changes do
    change set_attribute(:drive_at, &DateTime.utc_now/0),
      on: [:update],
      where: [action_is([:mark_paid, :cancel, :accept])]
  end

  multitenancy do
    parse_attribute {Tenant, :site_id, []}
    tenant_from_attribute {Tenant, :of_site, []}
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :order_id, :uuid do
      public? true
      description "The order it pays for, once the order is placed."
    end

    attribute :late_order_id, :uuid do
      public? true
      description "The order it came for, when that was cancelled before."
    end

    attribute :needs, :atom do
      public? true
      default :no_order
      constraints one_of: @reasons
      description "Why a person should look at it. Nothing once an order has it."
    end

    attribute :needs_since, :utc_datetime_usec do
      allow_nil? false
      public? true
      default &DateTime.utc_now/0
    end

    attribute :accepted_at, :utc_datetime_usec, public?: true
    attribute :accepted_by_id, :uuid, public?: true
    attribute :given_back_at, :utc_datetime_usec, public?: true
    attribute :given_back_by_id, :uuid, public?: true

    attribute :give_back_trouble, :atom do
      public? true
      constraints one_of: Trouble.names()

      description "Why the money that is given back is not back yet (`MishkaCommerce.Pay.Trouble`). Nothing while it is on its way."
    end

    attribute :going_back, :map do
      allow_nil? false
      default %{}
      description "What was asked to be given back (`MishkaCommerce.Pay.GoingBack`)."
    end

    attribute :credited, :decimal do
      allow_nil? false
      default 0

      description "What of it is kept, since the buyer got store credit for it. It never goes back as money too."
    end

    attribute :drive_at, :utc_datetime_usec do
      default &DateTime.utc_now/0
      description "When the job looks at it again. Nothing when it need not."
    end

    attribute :drive_tries, :integer, allow_nil?: false, default: 0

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

    attribute :fee, Amount do
      public? true
      description "What the provider took for it."
    end

    attribute :risk_level, :string do
      public? true
      constraints max_length: 40
      description "How risky the provider found it, in its word. Nothing when it does not say."
    end

    attribute :customer_email, :string, public?: true, writable?: false, sensitive?: true
    attribute :customer_name, :string, public?: true, writable?: false, sensitive?: true
  end

  calculations do
    calculate :sale?,
              :boolean,
              expr(
                key_set == :live and provider_created_at > ago(30, :day) and
                  (is_nil(needs) or needs != :not_from_shop)
              ) do
      public? true

      description "Whether it counts in the figures of a page: real money of this store, of the last 30 days."
    end
  end
end
