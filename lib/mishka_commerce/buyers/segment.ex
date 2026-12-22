# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Segment do
  @moduledoc """
  A group of a store's customers that fills itself: a name and one to three conditions, all of which hold for who is in it.
  It holds no list of people. `MishkaCommerce.Buyers.Segments` asks the database who fits each time it matters.

  Its `members` are written down all the same (`MishkaCommerce.Buyers.SegmentMember`), by a job every quarter
  of an hour, so that who joined and who left can be told to plugins and workflows, and a table can show them.

  A segment is of one store, as its customers are. It says who buys what, so it needs
  `admin:dashboard:commerce:customer`.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshOban, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.CustomerPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Buyers.Fragments.SegmentList
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Buyers.Calculations.Standing
  alias MishkaCommerce.Buyers.Changes.{FillSoon, Refreshed}
  alias MishkaCommerce.Buyers.{Helpers, SegmentFields, SegmentMember}
  alias MishkaCommerce.Buyers.Validations.Unused
  alias MishkaCommerce.Offers.Discount
  alias MishkaCommerce.Resources.Validations.Conditions

  @needed dgettext_noop("errors", "is required")
  @conditions {Conditions,
               on: :conditions,
               most: 3,
               fields: SegmentFields,
               else: dgettext_noop("errors", "needs one to three conditions")}

  postgres do
    table "mishka_commerce_segments"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end
  end

  oban do
    triggers do
      trigger :refresh do
        action :system_refresh
        read_action :system_all
        use_tenant_from_record? true
        queue :commerce
        scheduler_cron "*/15 * * * *"
        max_attempts 3
        worker_module_name MishkaCommerce.Buyers.Workers.RefreshSegment
        scheduler_module_name MishkaCommerce.Buyers.Schedulers.RefreshSegment
      end
    end
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
    field :note, :string, derives: "sanitize(trim, squish)"
  end

  actions do
    read :read do
      description "The store's segments."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :system_all do
      description "Every store's segments, for the job that keeps their members."
      multitenancy :allow_global
      pagination keyset?: true, required?: false
    end

    create :create do
      description "Saves a segment."
      primary? true
      accept [:name, :note, :conditions]
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
      validate @conditions
      change FillSoon
    end

    create :master_create do
      description "Saves a segment of any store, for a master."
      accept [:site_id, :name, :note, :conditions]
      validate {TenantContext, require_master: true}
      validate present(:name), message: @needed
      change TenantFromSite
      validate @conditions
      change FillSoon
    end

    update :update do
      description "Changes what it is called and what it is for. Who is in it stays."
      primary? true
      require_atomic? false
      accept [:name, :note]
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
    end

    update :system_refresh do
      description "Writes down who is in it now."
      require_atomic? false
      accept []
      change Refreshed
    end

    destroy :destroy do
      description "Deletes the group. The buyers stay."
      primary? true
      require_atomic? false
      validate {TenantContext, require_master: false}
      validate Unused
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action([:system_all, :system_refresh]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["segment", [nil, :site_id], "created"], transform: &Helpers.only_ids/1
    publish_all :create, ["area", "segments", "created"], transform: &Helpers.only_ids/1
    publish :update, ["segment", [nil, :site_id], "updated"], transform: &Helpers.only_ids/1
    publish :update, ["area", "segments", "changed"], transform: &Helpers.only_ids/1

    publish_all :destroy, ["segment", [nil, :site_id], "destroyed"],
      transform: &Helpers.only_ids/1

    publish_all :destroy, ["area", "segments", "deleted"], transform: &Helpers.only_ids/1
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 40
    end

    attribute :note, :string do
      public? true
      constraints max_length: 90
      description "What it is for, in the seller's own words."
    end

    attribute :conditions, {:array, :map} do
      allow_nil? false
      default []
      public? true
      constraints max_length: 3
      description "`field`, `op` and `value` of each (`MishkaCommerce.Buyers.SegmentFields`)."
    end

    attribute :filled_at, :utc_datetime_usec do
      writable? false
      description "When its members were last written down."
    end

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    has_many :members, SegmentMember

    has_many :discounts, Discount do
      filter expr(is_nil(removed_at))
    end
  end

  calculations do
    calculate :standing, :map, Standing do
      description "`now`, `mail` and `all`: who fits, who of them takes emails, and every customer."
    end

    calculate :found_by, :boolean do
      argument :text, :string, allow_nil?: false, constraints: [max_length: 200]
      calculation expr(contains(string_downcase(name), string_downcase(^arg(:text))))
    end
  end

  aggregates do
    count :members_count, :members, authorize?: false, multitenancy: :bypass
    count :discounts_count, :discounts, authorize?: false, multitenancy: :bypass
  end

  identities do
    identity :one_per_store, [:id]

    identity :one_of_a_name, [:name] do
      message dgettext_noop("errors", "is the name of a segment you have already")
    end
  end
end
