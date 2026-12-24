# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Letter do
  @moduledoc """
  One message to one person: an email, or the same by a way of a plugin (`MishkaCommerce.Plugin.EmailChannel`). It is the store's
  list of what was sent, and what keeps a message from being sent twice.

  ## Once

  `once` says what it is about: the id of an order, of a request, or that with a number. The database holds one row for each
  `email`, `once` and `channel` of a store, so a job that runs again, two nodes and a plugin that asks twice all find the row that is
  there. The row is written in the transaction of what happened, or by a job that transaction wrote, so an order that was taken
  back sends nothing and one that stands is never forgotten.

  ## Its way

  | State | |
  |---|---|
  | `waiting` | its job writes the text as late as it can, and gives it to the core's mailer |
  | `handed` | the mailer has it. The row, the core's own row and the core's job are one transaction |
  | `sent` | the provider took it |
  | `failed` | it was tried as often as it could be. "Send again" makes a new one |
  | `skipped` | nobody was written to, and `reason` says why (`MishkaCommerce.Mail.Why`) |
  | `bounced` | it came back, as a plugin of the provider said (`MishkaCommerce.Mail.heard/3`) |

  ## Who may see what

  The address, the name and the phone are the buyer's: they need the permission for orders or for customers on top of the one for
  this page. The text of an email is not kept, only its subject. A row goes after a year, and with the buyer it was to.

  A test order's letter never has the buyer's address at all.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshOban],
    fragments: [
      MishkaCommerce.Mail.Fragments.SentList,
      MishkaCommerce.Resources.Fragments.StorefrontPolicies
    ]

  import Ash.Expr

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Accounts.Types.Email
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Mail.Changes.{Again, InTime, Send, TryOut}
  alias MishkaCommerce.Mail.{Moments, ParcelMoments, Why}
  alias MishkaCommerce.Permissions
  alias MishkaCommerce.Resources.Changes.LinkKey
  alias MishkaCommerce.Resources.Types.Language

  @kept_days 365
  @states [:waiting, :handed, :sent, :failed, :skipped, :bounced]
  @buyers [:to, :name, :detail]
  @by_job {AshOban.Signals, queue: :commerce}

  @facts [
    :email,
    :once,
    :channel,
    :order_id,
    :shipment_id,
    :customer_id,
    :request_id,
    :cart_id,
    :by_hand,
    :to,
    :name,
    :phone,
    :language,
    :link,
    :words,
    :test,
    :trial,
    :again_of
  ]

  postgres do
    table "mishka_commerce_letters"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end

    custom_indexes do
      index [:site_id, :inserted_at]
      index [:site_id, :email, :inserted_at]
      index [:order_id], where: "order_id IS NOT NULL"
      index [:delivery_id], where: "delivery_id IS NOT NULL"
      index [:site_id, :message_id], where: "message_id IS NOT NULL"
      index [:inserted_at], where: "state = 'waiting'", name: "mishka_commerce_letters_waiting"
    end
  end

  oban do
    triggers do
      trigger :send do
        action :system_send
        read_action :system_of_all
        worker_read_action :system_of_all
        on_error :system_give_up
        use_tenant_from_record? true
        lock_for_update? false
        where expr(state == :waiting)
        scheduler_cron "*/5 * * * *"
        queue :commerce
        max_attempts 8
        scheduler_module_name __MODULE__.SendScheduler
        worker_module_name __MODULE__.SendWorker
      end

      trigger :forget_old do
        action :system_forget
        read_action :system_of_all
        use_tenant_from_record? true
        where expr(inserted_at < ago(@kept_days, :day))
        scheduler_cron "20 4 * * *"
        queue :commerce
        max_attempts 3
        scheduler_module_name __MODULE__.ForgetOldScheduler
        worker_module_name __MODULE__.ForgetOldWorker
      end
    end
  end

  actions do
    read :read do
      description "What the store sent."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :system_of_all do
      description "The letters of every store, for the jobs."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    create :system_post do
      description "A letter that is to go, or the one that is there for the same thing. One held back as no longer true waits anew."
      primary? true
      accept @facts
      upsert? true
      upsert_identity :one_a_thing
      upsert_condition expr(state == :skipped and reason == :no_longer)
      upsert_fields [:state, :reason, :to, :name, :phone, :link, :words, :language]
      change LinkKey
      change InTime
    end

    create :again do
      description "Sends a letter once more, to the address its order has by now."
      accept []
      argument :letter_id, :uuid, allow_nil?: false
      upsert? true
      upsert_identity :one_a_thing
      upsert_condition expr(false)
      validate {TenantContext, require_master: false}
      change Again
      change LinkKey
      change run_oban_trigger(:send)
    end

    create :try_out do
      description "Sends an email to the person who asks, to see how it looks."
      accept [:email, :language]
      validate {TenantContext, require_master: false}
      change TryOut
      change LinkKey
      change run_oban_trigger(:send)
    end

    update :system_send do
      description "Writes the email and hands it over, or says why nobody is written to."
      require_atomic? false
      change filter(expr(state == :waiting))
      change Send
    end

    update :system_outcome do
      description "What the mailer said."
      accept [:state, :reason, :detail, :delivery_id, :message_id, :sent_at]
    end

    update :system_heard do
      description "What the provider heard later: that it came back, or that it was opened."
      accept [:state, :reason, :opened_at]
    end

    update :system_give_up do
      description "Its job was tried as often as it could be."
      change filter(expr(state == :waiting))
      change set_attribute(:state, :failed)
      change set_attribute(:reason, :not_written)
      change set_attribute(:link, nil)
    end

    destroy :system_forget do
      description "Deletes an old letter, or one to a buyer who is erased."
      primary? true
    end

    action :system_told do
      description "Something happened to an order, a buyer or a product: whoever has to be written to is."
      argument :signal, :term, allow_nil?: false
      run Moments
    end

    action :system_told_parcel do
      description "A parcel moved: whoever waits for it is written to."
      argument :signal, :term, allow_nil?: false
      run ParcelMoments
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action([
             :system_of_all,
             :system_post,
             :system_send,
             :system_outcome,
             :system_heard,
             :system_give_up,
             :system_forget,
             :system_told,
             :system_told_parcel
           ]) do
      forbid_if always()
    end

    policy action(:again) do
      authorize_if {AccessPermissions,
                    permissions: Permissions.names(:order) ++ Permissions.names(:customer)}
    end
  end

  field_policies do
    field_policy_bypass :*, AshObanInteraction do
      authorize_if always()
    end

    field_policy @buyers do
      authorize_if {AccessPermissions,
                    permissions: Permissions.names(:order) ++ Permissions.names(:customer)}
    end

    field_policy :* do
      authorize_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"
    publish_all :create, ["area", "emails", "changed"]
    publish_all :update, ["area", "emails", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :email, :string do
      allow_nil? false
      public? true
      constraints max_length: 80
      description "Which email: the key of a `MishkaCommerce.Mail.Kind`."
    end

    attribute :once, :string do
      allow_nil? false
      constraints max_length: 200
      description "What it is about. The same thing is written about once."
    end

    attribute :channel, :string do
      allow_nil? false
      default "email"
      public? true
      constraints max_length: 80
      description "How it goes: `email`, or the key of a `MishkaCommerce.Plugin.EmailChannel`."
    end

    attribute :order_id, :uuid, public?: true
    attribute :shipment_id, :uuid, public?: true, description: "The parcel it is about."
    attribute :customer_id, :uuid, public?: true

    attribute :request_id, :uuid,
      description:
        "The request to be told when a product is back (`MishkaCommerce.Stock.letter/2`)."

    attribute :cart_id, :uuid, description: "The left cart it reminds of."

    attribute :by_hand, :boolean do
      allow_nil? false
      default false
      public? true
      description "Whether a person sent it, whatever the switch of the email says."
    end

    attribute :to, Email do
      public? true
      sensitive? true
      sortable? false
      constraints max_length: 320
    end

    attribute :name, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 200
    end

    attribute :phone, :string do
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 40
    end

    attribute :language, Language, allow_nil?: false, public?: true

    attribute :link, :string do
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 2000

      description "Where the button of an email goes that Commerce does not know the address of. Gone once it is sent."
    end

    attribute :words, :map do
      allow_nil? false
      default %{}
      filterable? false
      sortable? false
      description "What stands for the words in braces that only its sender knows."
    end

    attribute :test, :boolean, allow_nil?: false, default: false, public?: true

    attribute :trial, :boolean do
      allow_nil? false
      default false
      public? true
      description "Whether a person of the store tries the email out, on themself."
    end

    attribute :again_of, :uuid, public?: true, description: "The letter this one sends again."

    attribute :key, :string do
      allow_nil? false
      sensitive? true
      writable? false
      sortable? false
      description "What opens the pages its links lead to."
    end

    attribute :state, :atom do
      allow_nil? false
      default :waiting
      public? true
      constraints one_of: @states
    end

    attribute :reason, :atom do
      public? true
      constraints one_of: Why.all()
      description "Why it did not go (`MishkaCommerce.Mail.Why`)."
    end

    attribute :detail, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 300
      description "What the provider or a plugin said of it."
    end

    attribute :subject, :string, public?: true, constraints: [max_length: 300]
    attribute :delivery_id, :uuid, description: "The core's own row of it."

    attribute :message_id, :string do
      sortable? false
      constraints max_length: 300
      description "What the provider calls it."
    end

    attribute :sent_at, :utc_datetime_usec, public?: true
    attribute :opened_at, :utc_datetime_usec, public?: true
    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  signals_in do
    from MishkaCommerce.Orders.Signals do
      on :order_placed, :when_placed, action: :system_told, delivery: @by_job
      on :order_money, :when_paid, action: :system_told, delivery: @by_job
      on :order_changed, :when_changed, action: :system_told, delivery: @by_job
    end

    from MishkaCommerce.Delivery.Signals do
      on :shipment_moved, :when_parcel_moved, action: :system_told_parcel, delivery: @by_job
    end

    from MishkaCommerce.Stock.WaitingSignals do
      on :buyer_asked, :when_asked, action: :system_told, delivery: @by_job
      on :buyer_waited, :when_back, action: :system_told, delivery: @by_job
    end

    from MishkaCommerce.Buyers.Signals do
      on :credit_posted, :when_credited, action: :system_told, delivery: @by_job
    end
  end

  identities do
    identity :one_a_thing, [:email, :once, :channel]
    identity :one_a_key, [:key]
  end

  @doc "The states a letter can be in."
  @spec states() :: [atom()]
  def states, do: @states
end
