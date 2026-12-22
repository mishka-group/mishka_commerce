# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Location do
  @moduledoc """
  A place of the store that holds stock: the Shop, which every store has and an order takes from first, and
  up to five more, such as a storeroom. What a place holds is in `MishkaCommerce.Stock.StockLevel`.

  The Shop is made with the store (`MishkaCommerce.Provision`), or by the first stock that needs it
  (`MishkaCommerce.Stock.Places.main/1`). It is made before every other place, so its id is the lowest:
  the order places are asked for stock in is the order their rows are locked in.

  It stays for good. Another place is taken away (`:remove`) when nothing is left in it: its row stays, not
  `active`, for the log and for `:bring_back`, and its name is free again. Bins, shelves and pick walks are a
  warehouse system's, which is a plugin (`commerce:stock:locations`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshEvents.Events, GuardedStruct.AshResource],
    notifiers: [Ash.Notifier.PubSub],
    fragments: [
      MishkaCommerce.Stock.Fragments.PlaceTable,
      MishkaCommerce.Stock.Fragments.Kept,
      MishkaCommerce.Resources.Fragments.StockPolicies
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Stock.Validations.{Empty, RoomForPlace}

  @fields [:name, :note]

  postgres do
    table "mishka_commerce_locations"
    identity_wheres_to_sql one_main: "main", one_name: "active"
    calculations_to_sql name_key: "lower(name)"
  end

  events do
    event_log MishkaCommerce.EventLog

    only_actions [
      :create,
      :master_create,
      :update,
      :master_update,
      :remove,
      :master_remove,
      :bring_back,
      :master_bring_back
    ]
  end

  guardedstruct do
    auto_wire true

    field :name, :string,
      derives: "sanitize(trim, squish) validate(string, not_empty_string, max_len=30)"

    field :note, :string,
      derives: "sanitize(trim, squish) validate(optional=[string, max_len=60])"
  end

  actions do
    for {name, master?} <- [places: false, master_places: true] do
      read name do
        description "The places the store has, the Shop first."
        pagination offset?: true, keyset?: true, required?: false, countable: true
        filter expr(active)
        prepare build(sort: [id: :asc], load: [:units, :variant_count])
        multitenancy if(master?, do: :bypass_all, else: :enforce)
        validate {TenantContext, require_master: master?}
      end
    end

    create :create do
      description "Adds a place to the store."
      primary? true
      accept @fields
      validate {TenantContext, require_master: false}
      validate RoomForPlace
    end

    create :master_create do
      description "Adds a place to the store a master names."
      multitenancy :allow_global
      accept [:site_id | @fields]
      validate {TenantContext, require_master: true}
      change TenantFromSite
      validate RoomForPlace
    end

    update :update do
      description "Renames a place."
      primary? true
      require_atomic? false
      accept @fields
      validate {TenantContext, require_master: false}
    end

    update :master_update do
      description "Renames a place of any store."
      require_atomic? false
      multitenancy :bypass
      accept @fields
      validate {TenantContext, require_master: true}
    end

    update :remove do
      description "Takes an empty place away."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      validate Empty
      change set_attribute(:active, false)
    end

    update :master_remove do
      description "Takes an empty place of any store away."
      require_atomic? false
      multitenancy :bypass
      accept []
      validate {TenantContext, require_master: true}
      validate Empty
      change set_attribute(:active, false)
    end

    update :bring_back do
      description "Brings a place that was taken away back."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      validate RoomForPlace
      change set_attribute(:active, true)
    end

    update :master_bring_back do
      description "Brings a place of any store back."
      require_atomic? false
      multitenancy :bypass
      accept []
      validate {TenantContext, require_master: true}
      validate RoomForPlace
      change set_attribute(:active, true)
    end

    create :system_main do
      description "Makes the Shop, once."
      accept [:name]
      upsert? true
      upsert_identity :one_main
      upsert_fields [:updated_at]
      change set_attribute(:main, true)
    end
  end

  policies do
    policy action(:system_main) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "stock", "created"]
    publish_all :update, ["area", "stock", "changed"]
  end

  attributes do
    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 30
    end

    attribute :note, :string do
      public? true
      constraints max_length: 60
      description "What it is, in the store's own words."
    end

    attribute :main, :boolean do
      allow_nil? false
      default false
      writable? false
      public? true
      description "Whether it is the Shop."
    end

    attribute :active, :boolean do
      allow_nil? false
      default true
      writable? false
      public? true
      description "Off once the place was taken away."
    end
  end

  relationships do
    has_many :levels, MishkaCommerce.Stock.StockLevel
  end

  calculations do
    calculate :name_key, :string, expr(fragment("lower(?)", name))
  end

  aggregates do
    sum :units, :levels, :on_shelf, default: 0, multitenancy: :bypass

    count :variant_count, :levels do
      multitenancy :bypass
      filter expr(on_shelf > 0)
    end
  end

  identities do
    identity :one_per_store, [:id]

    identity :one_name, [:name_key] do
      where expr(active)
      field_names [:name]
      message dgettext_noop("errors", "is a place of this store already")
    end

    identity :one_main, [:site_id] do
      where expr(main)
    end
  end
end
