# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.PluginDay do
  @moduledoc """
  How often a plugin was asked or told in a store on a day, how long it took, and how often it failed with what: one row for a
  plugin, an event and a failure, the failure empty for the runs that went well. `MishkaCommerce.Extend.Runs` counts them and
  `MishkaCommerce.Extend.Health` reads them.

  A failure is the name of the error (`MishkaCommerce.Failure.text/2`), never its message, which may hold what a buyer typed.
  A day is forgotten after ninety.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshOban],
    fragments: [MishkaCommerce.Resources.Fragments.ExtendPolicies]

  postgres do
    table "mishka_commerce_plugin_days"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    custom_indexes do
      index [:day]
    end

    references do
      reference :site, on_delete: :delete
    end
  end

  oban do
    triggers do
      trigger :forget do
        action :system_forget
        read_action :system_every
        use_tenant_from_record? true
        where expr(day < ago(90, :day))
        scheduler_cron "40 3 * * *"
        queue :commerce
        max_attempts 5
        scheduler_module_name MishkaCommerce.Extend.PluginDay.ForgetScheduler
        worker_module_name MishkaCommerce.Extend.PluginDay.ForgetWorker
      end
    end
  end

  actions do
    read :read do
      description "The runs of the store's plugins."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :last_month do
      description "The last thirty days, of one plugin when it is named."
      argument :plugin, :string
      filter expr(day > date_add(today(), -30, :day))
      filter expr(is_nil(^arg(:plugin)) or plugin == ^arg(:plugin))
    end

    read :system_every do
      description "The days of every store, for the job that forgets the old ones."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    create :system_count do
      description "Adds what one node counted of a day."
      accept [:plugin, :event, :failure, :day, :count, :took_us, :last_at]
      upsert? true
      upsert_identity :one_a_day
      upsert_fields [:last_at]
      change atomic_update(:count, expr(count + upsert_conflict(:count)))
      change atomic_update(:took_us, expr(took_us + upsert_conflict(:took_us)))
    end

    destroy :system_forget do
      description "Forgets a day."
      primary? true
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action([:system_every, :system_count, :system_forget]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :day, :date, allow_nil?: false, public?: true

    attribute :plugin, :string do
      allow_nil? false
      public? true
      constraints max_length: 120
      description "The key its switch goes by, or `app:` and the package of a plain hook."
    end

    attribute :event, :string do
      allow_nil? false
      public? true
      constraints max_length: 120
      description "The event it ran on, or the function of a list's plugin that failed."
    end

    attribute :failure, :string do
      allow_nil? false
      public? true
      default ""
      constraints max_length: 200, allow_empty?: true
      description "The name of the error, empty for a run that went well."
    end

    attribute :count, :integer, allow_nil?: false, default: 0, public?: true
    attribute :took_us, :integer, allow_nil?: false, default: 0, public?: true
    attribute :last_at, :utc_datetime_usec, allow_nil?: false, public?: true
  end

  identities do
    identity :one_a_day, [:day, :plugin, :event, :failure]
  end
end
