# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.FlowStep do
  @moduledoc """
  A step the orders of a store go through, in the order of `position`. The flow is these rows, for every kind of step
  (ADR 0008):

  | `kind` | Comes from | A store may |
  |---|---|---|
  | `:core` | Commerce: Placed, Paid, Packed, Shipped, Delivered | rename it, say who does it and how long it may take |
  | `:plugin` | a plugin (`MishkaCommerce.Plugin.FlowStep`) that is on | the same. It leaves the flow with its plugin |
  | `:store` | a person of the store | move and delete it too |

  ## A step is never lost

  Orders keep the key of the step they reached, and the database refuses to drop a row an order stands on. So a deleted step,
  and one whose plugin is off, stays in the table with its place: `on?` is false, nobody reaches it any more, and an order
  that stands there goes on to the next step that is on. `:restore` and the plugin's switch bring it back as it was.

  A step of the store's own comes after Paid, since only the money brings an order there, and before the last one.

  ## Names

  `label` is what people read: the store's own `name`, else the first name, which a core step and a plugin's have in the
  reader's language. A step of the store's own has only its `name`, and never none. No two steps that are on have one name, whatever its letters.

  ## The times

  `took_seconds` is how long orders waited for the step in the last 30 days and `age_seconds` how long after they were placed they
  reached it, each the average over `took_count` orders. The job `:measure` writes them each hour from the history, so no
  page counts them.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events, AshOban, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.ExtendPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Orders.Fragments.FlowForm
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Orders.Calculations.StepWords
  alias MishkaCommerce.Orders.Changes.{InFlow, Measure}
  alias MishkaCommerce.Orders.FlowReport
  alias MishkaCommerce.Orders.Preparations.OnNow

  @needed dgettext_noop("errors", "is required")
  @gone dgettext_noop("errors", "This was deleted meanwhile. Look at the page again.")
  @fields [:name, :who, :target_hours]

  postgres do
    table "mishka_commerce_flow_steps"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end

    custom_indexes do
      index [:measured_at], all_tenants?: true
    end

    custom_statements do
      statement :own_steps_have_their_name do
        up "UPDATE mishka_commerce_flow_steps SET name = left(first_name, 24) WHERE kind = 'store' AND name IS NULL"
        down "SELECT 1"
      end
    end
  end

  events do
    event_log MishkaCommerce.EventLog

    only_actions [
      :add,
      :master_add,
      :update,
      :use_first_name,
      :show_to_buyer,
      :move_to,
      :remove,
      :restore
    ]
  end

  oban do
    triggers do
      trigger :measure do
        action :measure
        where expr(is_nil(measured_at) or measured_at < ago(55, :minute))
        queue :commerce
        scheduler_cron "7 * * * *"
        max_attempts 3
        read_action :to_measure
        use_tenant_from_record? true
        worker_module_name __MODULE__.MeasureWorker
        scheduler_module_name __MODULE__.MeasureScheduler
      end
    end
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
    field :who, :string, derives: "sanitize(trim, squish)"
  end

  actions do
    read :read do
      description "Every step the store ever had."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :in_order do
      description "The steps the orders go through now, first to last. A new store has them from the first read."
      filter expr(is_nil(removed_at))
      prepare build(sort: [position: :asc], load: [:label, :first_label, :reached_when, :on?])
      prepare OnNow
    end

    read :to_measure do
      description "The steps of every store the job counts the times of."
      multitenancy :allow_global
      pagination keyset?: true, required?: false
    end

    action :report, :map do
      description "How many orders wait at each step, and how many arrived (`MishkaCommerce.Orders.FlowReport`)."
      run fn %{tenant: site_id}, _context -> {:ok, FlowReport.of(site_id)} end
    end

    for {name, master?} <- [add: false, master_add: true] do
      create name do
        description "Adds a step of the store's own after the step `after`."
        multitenancy if(master?, do: :allow_global, else: :enforce)
        accept if(master?, do: [:site_id | @fields], else: @fields)
        argument :after, :string, allow_nil?: false
        validate {TenantContext, require_master: master?}
        for field <- @fields, do: validate(present(field), message: @needed)
        change TenantFromSite
        change {InFlow, does: :add}
      end
    end

    update :update do
      description "Another name, team or target. A core step or a plugin's without a name, or with the first one, has the first."
      primary? true
      require_atomic? false
      accept @fields
      validate {TenantContext, require_master: false}
      validate present(:who), message: @needed
      validate present(:target_hours), message: @needed
      change {InFlow, does: :name}
    end

    update :use_first_name do
      description "Takes the store's own name off."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {InFlow, does: :first_name}
    end

    update :show_to_buyer do
      description "Whether the buyer sees the step where they follow their order."
      require_atomic? false
      accept [:buyer_sees]
      validate {TenantContext, require_master: false}
    end

    update :move_to do
      description "Puts a step of the store's own at the place `to` of the steps that are on, counted from 0."
      require_atomic? false
      accept []
      argument :to, :integer, allow_nil?: false, constraints: [min: 0]
      validate {TenantContext, require_master: false}
      change {InFlow, does: :move}
    end

    update :remove do
      description "Takes a step of the store's own out of the flow. Orders that stand there go on to the next one."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {InFlow, does: :remove}
    end

    update :restore do
      description "Brings a deleted step back to its place."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {InFlow, does: :restore}
    end

    create :system_seed do
      description "Writes a step of Commerce or of a plugin (`MishkaCommerce.Orders.Flow`)."

      accept [
        :key,
        :kind,
        :first_name,
        :name,
        :who,
        :target_hours,
        :buyer_sees,
        :icon,
        :position
      ]
    end

    update :system_place do
      accept [:position]
    end

    update :measure do
      description "Counts how long the step really takes."
      accept []
      require_atomic? false
      change Measure
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action([:to_measure, :measure, :system_seed, :system_place]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "orders", "changed"]
    publish_all :update, ["area", "orders", "changed"], except: [:system_place, :measure]
  end

  validations do
    validate attribute_equals(:removed_at, nil),
      on: [:update],
      where: negate(action_is([:remove, :restore, :measure, :system_place])),
      message: @gone
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :key, :string do
      allow_nil? false
      public? true
      constraints max_length: 60
      description "What an order keeps. It never changes and is never used again."
    end

    attribute :kind, :atom do
      allow_nil? false
      default :store
      public? true
      constraints one_of: [:core, :plugin, :store]
    end

    attribute :name, :string do
      public? true
      constraints max_length: 24

      description "The store's own name of it. Nothing while a core step or a plugin's has its first name."
    end

    attribute :first_name, :string do
      public? true
      constraints max_length: 60
      description "The name it came with. A core step's is in `MishkaCommerce.Orders.Flow`."
    end

    attribute :who, :string do
      allow_nil? false
      public? true
      constraints max_length: 60

      description "Who does it, as it is named on the order: one of `MishkaCommerce.Orders.Flow.teams/0`, or a plugin's own word."
    end

    attribute :target_hours, :integer do
      allow_nil? false
      default 0
      public? true
      constraints min: 0, max: 720
      description "How long an order may wait for it. 0 is no target."
    end

    attribute :buyer_sees, :boolean, allow_nil?: false, default: true, public?: true
    attribute :icon, :string, public?: true, constraints: [max_length: 40]
    attribute :position, :integer, allow_nil?: false, default: 0, public?: true
    attribute :removed_at, :utc_datetime_usec, writable?: false

    attribute :took_seconds, :integer, public?: true, writable?: false
    attribute :age_seconds, :integer, public?: true, writable?: false

    attribute :took_count, :integer,
      allow_nil?: false,
      default: 0,
      public?: true,
      writable?: false

    attribute :measured_at, :utc_datetime_usec, writable?: false

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  calculations do
    calculate :label, :string, {StepWords, say: :label} do
      public? true
      description "The name people read, in their language."
    end

    calculate :first_label, :string, {StepWords, say: :first} do
      public? true
      description "The name it came with."
    end

    calculate :reached_when, :string, {StepWords, say: :reached} do
      public? true
      description "What brings an order to it, to end the sentence \"Reached when: ...\"."
    end

    calculate :on?, :boolean, {StepWords, say: :on} do
      public? true
      description "Whether orders go through it now: not deleted, and its plugin is on."
    end
  end

  identities do
    identity :one_per_store, [:id]
    identity :key, [:key]
  end
end
