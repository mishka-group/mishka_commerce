# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.RecordType do
  @moduledoc """
  A record of the shop's own kind that many products share: a size chart, a designer, a care guide (#56). It is written once
  (`MishkaCommerce.Custom.TypeRecord`), and a product, a variant or a collection picks one instead of repeating the words.

  `fields` says what a record of it holds, one to twelve, each of a kind of `MishkaCommerce.Custom.Kinds.in_a_type/1`:

      %{"key" => "height", "name" => "Height", "kind" => "number"}

  The key of such a field is made from its first name and stays when it is renamed, so what the records hold is found again. One
  that is taken out takes its values with it.

  Each kind of record in `picked_on` has a `MishkaCommerce.Custom.Field` of the kind `record` with the type's name and key. This
  resource keeps them: they are made, renamed and put away with the type.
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
      MishkaCommerce.Custom.Fragments.TypeScreen
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Custom.Changes.DefineType
  alias MishkaCommerce.Custom.{Field, TypeRecord}

  @picked_on [:product, :variant, :collection]
  @given [:name, :fields, :picked_on]
  @needed dgettext_noop("errors", "is required")

  @doc "The kinds of record that can pick one."
  @spec picked_on() :: [atom()]
  def picked_on, do: @picked_on

  postgres do
    table "mishka_commerce_record_types"
    repo Application.compile_env!(:mishka_cms_core, :repo)
    calculations_to_sql name_key: "lower(name)"
    identity_wheres_to_sql one_of_a_name: "archived_at IS NULL"

    references do
      reference :site, on_delete: :delete
    end
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:add, :master_add, :update, :archive, :restore]
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"

    sub_field :fields, {:array, :map}, structs: true, authorized_fields: true do
      field :key, :string, derives: "sanitize(trim) validate(optional=[string, max_len=47])"

      field :name, :string,
        enforce: true,
        derives: "sanitize(trim, squish) validate(string, not_empty, max_len=30)"

      field :kind, :string,
        default: "text",
        derives: "sanitize(trim) validate(string, not_empty, max_len=20)"
    end
  end

  actions do
    read :read do
      description "Every record type of the store, the archived ones too."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    for {name, master?} <- [add: false, master_add: true] do
      create name do
        description "Makes a record type, and its field on each kind of record that picks one."
        multitenancy if(master?, do: :allow_global, else: :enforce)
        accept if(master?, do: [:site_id | @given], else: @given)
        validate {TenantContext, require_master: master?}
        validate present(:name), message: @needed
        change TenantFromSite
        change {DefineType, does: :add}
      end
    end

    update :update do
      description "Another name, other fields, or other records that pick one. The key stays."
      primary? true
      require_atomic? false
      accept @given
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
      change {DefineType, does: :save}
    end

    update :archive do
      description "Puts it away with its field on every record. Its records and who picked them are kept."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change set_attribute(:archived_at, &DateTime.utc_now/0)
      change {DefineType, does: :archive}
    end

    update :restore do
      description "Brings it back, with who picked what."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change set_attribute(:archived_at, nil)
      change {DefineType, does: :restore}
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

    attribute :key, :string do
      allow_nil? false
      public? true
      writable? false
      constraints max_length: 47
      description "What the API names it by. It never changes."
    end

    attribute :fields, {:array, :map} do
      allow_nil? false
      default []
      public? true
      constraints max_length: 12
      description "`key`, `name` and `kind` of what a record of it holds."
    end

    attribute :picked_on, {:array, :atom} do
      allow_nil? false
      default [:product]
      public? true
      constraints items: [one_of: @picked_on]
    end

    attribute :archived_at, :utc_datetime_usec, public?: true, writable?: false

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    has_many :records, TypeRecord, destination_attribute: :type_id, sort: [position: :asc]
    has_many :picks, Field, destination_attribute: :type_id
  end

  calculations do
    calculate :name_key, :string, expr(fragment("lower(?)", name))

    calculate :used, :map, MishkaCommerce.Custom.Calculations.TypeUse do
      public? true
      description "Its records, and how many records of the store picked one."
    end
  end

  identities do
    identity :one_per_store, [:id]

    identity :one_key, [:key],
      message: dgettext_noop("errors", "is the key of another record type")

    identity :one_of_a_name, [:name_key] do
      where expr(is_nil(archived_at))
      field_names [:name]
      message dgettext_noop("errors", "is the name of another record type")
    end
  end
end
