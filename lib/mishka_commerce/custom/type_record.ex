# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.TypeRecord do
  @moduledoc """
  One record of a record type (`MishkaCommerce.Custom.RecordType`): the size chart of the mugs, one designer. A change of it
  shows on every product that picked it.

  `values` holds what the fields of the type ask for, by the field's key within the type, each checked as a custom field's is
  (`MishkaCommerce.Custom.Kinds.cast/3`). One that is put away stays on the products that picked it and shows nowhere.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.ExtendPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Custom.Fragments.RecordScreen
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Custom.Changes.KeepRecord
  alias MishkaCommerce.Custom.RecordType

  @needed dgettext_noop("errors", "is required")

  postgres do
    table "mishka_commerce_type_records"
    repo Application.compile_env!(:mishka_cms_core, :repo)
    calculations_to_sql name_key: "lower(name)"
    identity_wheres_to_sql one_of_a_name: "archived_at IS NULL"

    references do
      reference :site, on_delete: :delete

      reference :type,
        on_delete: :delete,
        match_with: [site_id: :site_id],
        match_type: :full,
        index?: true
    end
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:add, :update, :archive, :restore]
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
  end

  actions do
    read :read do
      description "The records of every type of the store, the ones put away too."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :add do
      description "Adds a record at the end of its type."
      primary? true
      accept [:type_id, :name, :values]
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
      change KeepRecord
    end

    update :update do
      description "Another name or other values, on every product that picked it."
      primary? true
      require_atomic? false
      accept [:name, :values]
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
      change KeepRecord
    end

    update :archive do
      description "Puts it away. Who picked it keeps the pick."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change set_attribute(:archived_at, &DateTime.utc_now/0)
    end

    update :restore do
      description "Brings it back."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change set_attribute(:archived_at, nil)
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "fields", "created"]
    publish_all :update, ["area", "fields", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 40
    end

    attribute :values, :map do
      allow_nil? false
      default %{}
      public? true
      description "By the key of the type's field."
    end

    attribute :position, :integer do
      allow_nil? false
      default 0
      writable? false
      public? true
    end

    attribute :archived_at, :utc_datetime_usec, public?: true, writable?: false

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    belongs_to :type, RecordType do
      allow_nil? false
      attribute_public? true
    end
  end

  calculations do
    calculate :name_key, :string, expr(fragment("lower(?)", name))
  end

  identities do
    identity :one_per_store, [:id]

    identity :one_of_a_name, [:type_id, :name_key] do
      where expr(is_nil(archived_at))
      field_names [:name]
      message dgettext_noop("errors", "is the name of another record of this type")
    end
  end
end
