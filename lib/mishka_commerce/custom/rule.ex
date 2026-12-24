# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Rule do
  @moduledoc """
  "When this happens, if this is so, do that": a rule a seller makes for one store (#57).

      MishkaCommerce.add_rule(
        %{
          name: "Check a large order by hand",
          event: "order.paid",
          conditions: [%{"field" => "total", "op" => "over", "value" => %{"amount" => "150.00", "currency" => "USD"}}],
          steps: [%{"field" => "hold"}, %{"field" => "tell"}]
        },
        tenant: site_id, actor: admin)

  | Part | What it is | From |
  |---|---|---|
  | `event` | when | `MishkaCommerce.Custom.Moments` |
  | `conditions` | none to three, which all hold | `MishkaCommerce.Custom.RuleParts.asked/2` |
  | `steps` | one to three, one after the other | `MishkaCommerce.Custom.RuleParts.done/2` |

  Every part is data that names something Commerce or a plugin knows. Nothing a seller writes is run as code.

  A rule that is `on` runs for each record its event happens to, in a job (`MishkaCommerce.Custom.RuleRun`), and what it does starts
  no other rule. `:turn` stops it at once. `:archive` takes it out of the list and stops it, and what it did stays; `:restore` is the
  Undo of that. A run has the parts as they were when it began, so a saved change counts from the next one.

  It needs `admin:dashboard:commerce:settings`.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    primary_read_warning?: false,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.SettingsPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Custom.Fragments.RuleForm
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Custom.{Moments, RuleRun}
  alias MishkaCommerce.Custom.Validations.Parts

  @given [:name, :event, :conditions, :steps]
  @needed dgettext_noop("errors", "is required")
  @most 3

  @doc "The most conditions, and the most steps, of one rule."
  @spec most() :: pos_integer()
  def most, do: @most

  postgres do
    table "mishka_commerce_rules"
    repo Application.compile_env!(:mishka_cms_core, :repo)
    calculations_to_sql name_key: "lower(name)"
    identity_wheres_to_sql one_of_a_name: "archived_at IS NULL"

    references do
      reference :site, on_delete: :delete
    end

    custom_indexes do
      index [:site_id, :event], where: "\"on\" AND archived_at IS NULL"
    end
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:add, :master_add, :update, :turn, :archive, :restore]
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
  end

  actions do
    read :read do
      description "The rules of the store that were not deleted, the oldest first."
      primary? true
      filter expr(is_nil(archived_at))
      prepare build(sort: [inserted_at: :asc, id: :asc])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :every do
      description "The deleted ones too, for an Undo."
    end

    read :system_listening do
      description "The rules of the store that wait for an event."
      argument :event, :string, allow_nil?: false
      filter expr(on and is_nil(archived_at) and event == ^arg(:event))
    end

    for {name, master?} <- [add: false, master_add: true] do
      create name do
        description "Makes a rule, switched on."
        multitenancy if(master?, do: :allow_global, else: :enforce)
        accept if(master?, do: [:site_id | @given], else: @given)
        validate {TenantContext, require_master: master?}
        validate present(:name), message: @needed
        change TenantFromSite
        validate Parts
      end
    end

    update :update do
      description "Changes any part of it. It counts from the next time the rule runs."
      primary? true
      require_atomic? false
      accept @given
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
      validate Parts
    end

    update :turn do
      description "Switches it on or off."
      accept [:on]
      validate {TenantContext, require_master: false}
    end

    update :archive do
      description "Deletes it from the list. It stops at once, and what it did stays."
      accept []
      validate {TenantContext, require_master: false}
      change set_attribute(:archived_at, &DateTime.utc_now/0)
    end

    update :restore do
      description "Brings a deleted one back."
      accept []
      validate {TenantContext, require_master: false}
      change set_attribute(:archived_at, nil)
    end
  end

  policies do
    policy action(:system_listening) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["rule", [nil, :site_id], "created"]
    publish_all :create, ["area", "rules", "created"]
    publish_all :update, ["rule", [nil, :site_id], "updated"]
    publish_all :update, ["area", "rules", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 60
      description "For the people of the store. One of a name, whatever the case of its letters."
    end

    attribute :event, :string do
      allow_nil? false
      default "order.paid"
      public? true
      constraints match: ~r/\A(#{Enum.map_join(Moments.all(), "|", &Regex.escape/1)})\z/
      description "When it runs."
    end

    attribute :conditions, {:array, :map} do
      allow_nil? false
      default []
      public? true
      constraints max_length: @most
      description "`field`, `op` and `value` of each. They all hold for a record it runs for."
    end

    attribute :steps, {:array, :map} do
      allow_nil? false
      default []
      public? true
      constraints max_length: @most
      description "`field` and `value` of each, in their order."
    end

    attribute :on, :boolean do
      allow_nil? false
      default true
      public? true
      description "Whether it runs."
    end

    attribute :archived_at, :utc_datetime_usec, public?: true

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    has_many :runs, RuleRun
  end

  calculations do
    calculate :name_key, :string, expr(fragment("lower(?)", name))
  end

  aggregates do
    count :ran, :runs do
      public? true
      authorize? false
      filter expr(state == :done and inserted_at > ago(30, :day))
      description "How often it did what it says in the last 30 days."
    end

    max :last_ran_at, :runs, :ended_at do
      public? true
      authorize? false
      filter expr(state == :done)
    end

    count :failed, :runs do
      public? true
      authorize? false
      filter expr(state == :failed)
      description "The runs that wait for somebody to try them again."
    end
  end

  identities do
    identity :one_per_store, [:id]

    identity :one_of_a_name, [:name_key] do
      where expr(is_nil(archived_at))
      field_names [:name]
      message dgettext_noop("errors", "is the name of a rule you have already")
    end
  end
end
