# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.ProductFeed do
  @moduledoc """
  A feed of a store as it was built last (`MishkaCommerce.Plugin.Feed`): when, how many products are in it, how many were left out and
  why. The file is in its parts (`MishkaCommerce.Storefront.FeedPart`), those of `version`, so a reader of the old file is not
  cut off while the new one is written.

  The trigger `:build` runs every minute and builds a feed nobody built yet, one a person asked for, one that is an hour old, and
  one whose products changed (`changed_at`) ten minutes after the last time or later.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshOban],
    fragments: [MishkaCommerce.Resources.Fragments.StorefrontPolicies]

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Storefront.Changes.BuildFeed

  @names ["admin:dashboard:commerce:storefront", "admin:api:commerce:storefront"]
  @hidden [:count, :left_out, :examples, :no_barcode, :failed]

  postgres do
    table "mishka_commerce_product_feeds"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end
  end

  oban do
    triggers do
      trigger :build do
        action :system_build
        read_action :system_every
        use_tenant_from_record? true

        where expr(
                is_nil(built_at) or asked_at > built_at or built_at < ago(1, :hour) or
                  (changed_at > built_at and built_at < ago(10, :minute))
              )

        scheduler_cron "* * * * *"
        queue :commerce_io
        max_attempts 3
        scheduler_module_name MishkaCommerce.Storefront.ProductFeed.BuildScheduler
        worker_module_name MishkaCommerce.Storefront.ProductFeed.BuildWorker
      end
    end
  end

  actions do
    read :read do
      description "The feeds of the store."
      primary? true
      pagination offset?: true, keyset?: true, required?: false
    end

    read :public_by_key do
      description "Where the file of a feed is, for whoever has its address."
      get? true
      argument :key, :string, allow_nil?: false
      filter expr(key == ^arg(:key) and not is_nil(version))
      prepare build(select: [:id, :site_id, :key, :version, :built_at])
    end

    read :system_every do
      description "The feeds of every store, for the job that builds them."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    create :system_open do
      description "The row of a feed that is on, made once."
      accept [:key]
      upsert? true
      upsert_identity :one_a_key
      upsert_fields [:updated_at]
    end

    update :build_now do
      description "Asks for it to be built again, within a minute."
      accept []
      change set_attribute(:asked_at, &DateTime.utc_now/0)
      change run_oban_trigger(:build)
    end

    update :system_changed do
      description "Notes that the products of the store changed."
      accept []
      change set_attribute(:changed_at, &DateTime.utc_now/0)
    end

    update :system_build do
      description "Builds the file and puts it in the place of the one before."
      require_atomic? false
      change BuildFeed
    end

    destroy :system_close do
      description "Takes a feed away, whose plugin is gone."
      primary? true
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action(:public_by_key) do
      authorize_if always()
    end

    policy action([:system_every, :system_open, :system_changed, :system_build, :system_close]) do
      forbid_if always()
    end
  end

  field_policies do
    field_policy @hidden do
      authorize_if {AccessPermissions, permissions: @names}
    end

    field_policy :* do
      authorize_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :key, :string, allow_nil?: false, public?: true, constraints: [max_length: 80]
    attribute :version, :uuid, public?: true

    attribute :count, :integer do
      allow_nil? false
      default 0
      public? true
      filterable? false
      sortable? false
      description "How many products are in it."
    end

    attribute :left_out, :map do
      allow_nil? false
      default %{}
      public? true
      filterable? false
      sortable? false
      description "How many products each reason left out."
    end

    attribute :examples, {:array, :map} do
      allow_nil? false
      default []
      public? true
      filterable? false
      sortable? false
      description "The first products left out, each with its `id`, its `name` and `why`."
    end

    attribute :no_barcode, :integer do
      allow_nil? false
      default 0
      public? true
      filterable? false
      sortable? false
      description "How many products in it have no barcode, which some sites ask for."
    end

    attribute :built_at, :utc_datetime_usec, public?: true

    attribute :asked_at, :utc_datetime_usec do
      public? false
    end

    attribute :changed_at, :utc_datetime_usec

    attribute :failed, :boolean do
      allow_nil? false
      default false
      public? true
      filterable? false
      sortable? false
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  identities do
    identity :one_per_store, [:id]
    identity :one_a_key, [:key]
  end
end
