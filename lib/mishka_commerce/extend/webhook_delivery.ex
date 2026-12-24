# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.WebhookDelivery do
  @moduledoc """
  One call to a `MishkaCommerce.Extend.Webhook`: which event, of which record, and what the address answered.

  The body is never kept. The row names the record, and the body is made from it as it is sent
  (`MishkaCommerce.Extend.Body`), so nothing of an order stands here twice and there is no secret to find: of the answer only
  its number is kept, never its words. What was so at the moment and nowhere else later is in `facts`
  (`MishkaCommerce.Extend.Outward`).

  ## Its way

  | `state` | |
  |---|---|
  | `:waiting` | it is about to be sent, or tried again at `next_try_at` |
  | `:sent` | the address answered with a 2xx |
  | `:lost` | five tries failed, or it was given up: `failure` says why |

  The trigger `:deliver` sends it at once and tries it again after a minute, 15 minutes, 2 hours and 12 hours, five tries within
  a day. The `id` goes with each try, so the other side knows a call it had already. `:send_again` starts a lost one over for a
  person who asks.
  Rows are deleted after 30 days.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    primary_read_warning?: false,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshOban],
    fragments: [
      MishkaCommerce.Resources.Fragments.DeveloperPolicies,
      MishkaCommerce.Extend.Fragments.DeliveryScreen
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCommerce.Extend.Changes.{Pace, Send, StartOver}
  alias MishkaCommerce.Extend.{Outward, Webhook}

  @failures [:answer, :no_answer, :no_way, :address, :redirect, :off, :unreadable, :broken]

  postgres do
    table "mishka_commerce_webhook_deliveries"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :webhook, on_delete: :delete
    end

    custom_indexes do
      index [:webhook_id, :inserted_at]
      index [:next_try_at], where: "state = 'waiting'", all_tenants?: true
      index [:inserted_at], all_tenants?: true
    end
  end

  oban do
    triggers do
      trigger :deliver do
        action :system_send
        read_action :system_every
        use_tenant_from_record? true
        lock_for_update? false
        where expr(state == :waiting and next_try_at <= now())
        scheduler_cron "* * * * *"
        queue :commerce_hooks
        max_attempts 2
        on_error :system_broken
        scheduler_module_name MishkaCommerce.Extend.WebhookDelivery.DeliverScheduler
        worker_module_name MishkaCommerce.Extend.WebhookDelivery.DeliverWorker
      end

      trigger :prune do
        action :system_prune
        read_action :system_every
        use_tenant_from_record? true
        lock_for_update? false
        where expr(inserted_at < ago(30, :day))
        scheduler_cron "20 3 * * *"
        queue :commerce_hooks
        scheduler_module_name MishkaCommerce.Extend.WebhookDelivery.PruneScheduler
        worker_module_name MishkaCommerce.Extend.WebhookDelivery.PruneWorker
      end
    end
  end

  actions do
    read :read do
      description "The calls of the store, the newest first."
      primary? true
      prepare build(sort: [inserted_at: :desc, id: :desc])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :system_every do
      description "The calls of every store, for the job that sends them."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    create :system_open do
      description "Notes a call and sends it. Opened twice for one happening, it is the row that is there."
      accept [:webhook_id, :event, :record_id, :called, :facts, :happening_id, :happened_at]
      upsert? true
      upsert_identity :once
      upsert_fields []
      upsert_condition expr(false)
      change set_attribute(:next_try_at, &DateTime.utc_now/0)
      change run_oban_trigger(:deliver)
    end

    create :send_test do
      description "Sends the webhook a made-up record of the first of its events, marked as a test."
      accept []
      argument :webhook_id, :uuid, allow_nil?: false
      change {Pace, name: "test", most: 10}
      change {StartOver, test: true}
      change run_oban_trigger(:deliver)
    end

    update :send_again do
      description "Sends one that was lost once more, with five new tries."
      require_atomic? false
      accept []
      change {Pace, name: "again", most: 60}
      change StartOver
      change run_oban_trigger(:deliver)
    end

    update :system_send do
      description "One try: calls the address, and notes what it answered or when to try again."
      require_atomic? false
      accept []
      change Send
    end

    update :system_give_up do
      description "Stops trying."
      accept [:failure]
      change set_attribute(:state, :lost)
      change set_attribute(:next_try_at, nil)
    end

    update :system_broken do
      description "Stops trying what this server fails to send."
      accept []
      change set_attribute(:state, :lost)
      change set_attribute(:failure, :broken)
      change set_attribute(:next_try_at, nil)
    end

    destroy :system_prune do
      description "Deletes a call after 30 days."
      primary? true
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action([
             :system_every,
             :system_open,
             :system_send,
             :system_give_up,
             :system_broken,
             :system_prune
           ]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["webhook_delivery", [nil, :site_id], "created"]
    publish_all :create, ["area", "deliveries", "created"]
    publish_all :update, ["webhook_delivery", [nil, :site_id], "updated"]
    publish_all :update, ["area", "deliveries", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :event, :string do
      allow_nil? false
      public? true
      constraints match: ~r/\A(#{Enum.map_join(Outward.all(), "|", &Regex.escape/1)})\z/
    end

    attribute :record_id, :string, public?: true, constraints: [max_length: 60]

    attribute :called, :string do
      public? true
      constraints max_length: 60
      description "What a person calls the record: the number of an order."
    end

    attribute :facts, :map do
      allow_nil? false
      public? true
      default %{}

      description "What was so when it happened, and may be otherwise as it is sent: the step, the state."
    end

    attribute :happening_id, :uuid do
      description "The `MishkaCommerce.Extend.Happening` it tells of, which is gone by then. A test has none."
    end

    attribute :happened_at, :utc_datetime_usec, public?: true

    attribute :test, :boolean, allow_nil?: false, public?: true, default: false

    attribute :state, :atom do
      allow_nil? false
      public? true
      default :waiting
      constraints one_of: [:waiting, :sent, :lost]
    end

    attribute :failure, :atom do
      public? true
      constraints one_of: @failures
      description "Why the last try did not arrive."
    end

    attribute :status_code, :integer, public?: true
    attribute :tries, :integer, allow_nil?: false, public?: true, default: 0
    attribute :next_try_at, :utc_datetime_usec, public?: true
    attribute :took_ms, :integer, public?: true
    attribute :tried_at, :utc_datetime_usec, public?: true

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :webhook, Webhook do
      allow_nil? false
      public? true
      read_action :every
    end
  end

  identities do
    identity :once, [:webhook_id, :happening_id]
  end
end
