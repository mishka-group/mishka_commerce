# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.RuleRun do
  @moduledoc """
  One run of a rule (`MishkaCommerce.Custom.Rule`): for which record, and how it went.

  | `state` | |
  |---|---|
  | `:waiting` | its job is about to look at the record |
  | `:done` | the conditions held, and every step is done |
  | `:skipped` | a condition did not hold, the rule was switched off meanwhile, or the record is gone. `why` says which |
  | `:failed` | a step could not be done: `error` is the sentence. The team is told, and a person can try it again |

  A rule runs **once for an event**: `heard` is the key of what happened (`MishkaCommerce.Custom.Moments`), and one rule has one row for
  one key. The row has the conditions and steps as they were when it was opened. `outcomes` has how each step went, in their order, so a
  second try goes on where the first stopped.

  The trigger `:perform` does it as soon as the row is written, and every minute for what was missed. Rows are deleted after 90
  days, and the skipped ones after 7.

  Who keeps the rules sees that it ran and how it went. Which order or product it was, and the sentence of a failure, is for who may
  read orders or products.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    primary_read_warning?: false,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshOban],
    fragments: [
      MishkaCommerce.Resources.Fragments.SettingsPolicies,
      MishkaCommerce.Custom.Fragments.RunScreen
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Custom.Changes.Perform
  alias MishkaCommerce.Custom.Rule
  alias MishkaCommerce.Permissions

  @record [:record_id, :variant_id, :called, :heard, :error]
  @whys [:no_match, :switched_off, :gone]

  postgres do
    table "mishka_commerce_rule_runs"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete

      reference :rule, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
    end

    custom_indexes do
      index [:rule_id, :inserted_at], all_tenants?: true
      index [:inserted_at], where: "state = 'waiting'", name: "mishka_commerce_rule_runs_waiting"
      index [:inserted_at], all_tenants?: true, name: "mishka_commerce_rule_runs_age"
    end
  end

  oban do
    triggers do
      trigger :perform do
        action :system_perform
        read_action :system_every
        use_tenant_from_record? true
        lock_for_update? false
        where expr(state == :waiting)
        scheduler_cron "* * * * *"
        queue :commerce
        max_attempts 3
        on_error :system_broken
        scheduler_module_name MishkaCommerce.Custom.Schedulers.PerformRule
        worker_module_name MishkaCommerce.Custom.Workers.PerformRule
      end

      trigger :prune do
        action :system_prune
        read_action :system_every
        use_tenant_from_record? true
        lock_for_update? false

        where expr(
                inserted_at < ago(90, :day) or
                  (state == :skipped and inserted_at < ago(7, :day))
              )

        scheduler_cron "40 3 * * *"
        queue :commerce
        scheduler_module_name MishkaCommerce.Custom.Schedulers.PruneRuleRuns
        worker_module_name MishkaCommerce.Custom.Workers.PruneRuleRuns
      end
    end
  end

  actions do
    read :read do
      description "The runs of the store, the newest first."
      primary? true
      prepare build(sort: [inserted_at: :desc, id: :desc])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :system_every do
      description "The runs of every store, for the jobs."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    create :system_open do
      description "Notes that a rule heard its event, and has it done. Heard twice, it is the row that is there."

      accept [
        :rule_id,
        :event,
        :subject,
        :record_id,
        :variant_id,
        :called,
        :heard,
        :conditions,
        :steps
      ]

      upsert? true
      upsert_identity :once
      upsert_fields []
      upsert_condition expr(false)
      change run_oban_trigger(:perform)
    end

    update :system_perform do
      description "Looks whether the conditions hold, and does the steps."
      require_atomic? false
      transaction? false
      accept []
      change Perform
    end

    update :system_note do
      description "How far it is, written after each step."
      accept [:state, :why, :outcomes, :error, :called, :ended_at]
    end

    update :system_broken do
      description "Notes what this server failed to do."
      require_atomic? false
      accept []
      change {Perform, broken: true}
    end

    update :again do
      description "Tries a failed one again, from the step that failed."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}

      validate attribute_equals(:state, :failed),
        message: dgettext_noop("errors", "did not fail")

      change set_attribute(:state, :waiting)
      change set_attribute(:error, nil)
      change set_attribute(:ended_at, nil)
      change run_oban_trigger(:perform)
    end

    destroy :system_prune do
      description "Forgets an old one."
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
             :system_perform,
             :system_note,
             :system_broken,
             :system_prune
           ]) do
      forbid_if always()
    end
  end

  field_policies do
    private_fields :include

    field_policy_bypass :*, AshObanInteraction do
      authorize_if always()
    end

    field_policy @record, expr(subject == :order) do
      authorize_if {AccessPermissions, permissions: Permissions.names(:order)}
    end

    field_policy @record, expr(subject == :product) do
      authorize_if {AccessPermissions, permissions: Permissions.names(:catalogue)}
    end

    field_policy :* do
      authorize_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :update, ["rule_run", [nil, :site_id], "updated"]
    publish_all :update, ["area", "rules", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :event, :string, allow_nil?: false, public?: true, constraints: [max_length: 60]

    attribute :subject, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:order, :product]
      description "What `record_id` is of."
    end

    attribute :record_id, :uuid, allow_nil?: false, public?: true

    attribute :variant_id, :uuid do
      public? true
      description "The variant, for an event of the stock."
    end

    attribute :called, :string do
      public? true
      constraints max_length: 200
      description "What a person calls the record: the number of an order."
    end

    attribute :heard, :string do
      allow_nil? false
      constraints max_length: 120
      description "The key of what happened, so a rule runs once for it."
    end

    attribute :conditions, {:array, :map}, allow_nil?: false, default: []
    attribute :steps, {:array, :map}, allow_nil?: false, default: [], public?: true

    attribute :outcomes, {:array, :atom} do
      allow_nil? false
      default []
      public? true
      constraints items: [one_of: [:done, :nothing]]
      description "How each finished step went. `:nothing` had nothing to do it to."
    end

    attribute :state, :atom do
      allow_nil? false
      default :waiting
      public? true
      constraints one_of: [:waiting, :done, :skipped, :failed]
    end

    attribute :why, :atom do
      public? true
      constraints one_of: @whys
      description "Why it was skipped."
    end

    attribute :error, :string, public?: true, constraints: [max_length: 400]
    attribute :ended_at, :utc_datetime_usec, public?: true

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    belongs_to :rule, Rule do
      allow_nil? false
      attribute_public? true
    end
  end

  identities do
    identity :once, [:rule_id, :heard]
  end
end
