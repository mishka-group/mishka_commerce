# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Field do
  @moduledoc """
  A field a store adds to its products, variants, orders, customers or collections: a glaze, a roast date, an order number of
  the buyer's own (#56).

      MishkaCommerce.add_field(
        %{record: :product, name: "Glaze", kind: "choice", choices: ["Oat", "Moss"], places: [:editor, :shop, :filter]},
        tenant: site_id, actor: admin)

  This row says what the field is. What a record has in it is in the record's own `custom`, by the field's `key`
  (`MishkaCommerce.Custom.Fragments`), and `MishkaCommerce.Custom.FieldValue` has the same once more for a filter and a sort.

  ## What never changes

  The `key` and the `kind`, so what was saved stays readable and whoever reads the API or an import by the key goes on
  reading it. A new name changes neither. A choice taken out of the list stays on the records that have it.

  ## Away and back

  `:archive` takes the field out of every form, filter, page and the API, and the records keep their values: `:restore` brings
  both back. `:erase` is for good and only for an archived one. A job then takes the value out of the records, some at a time,
  and the row goes last.

  A field whose kind is of a plugin (`MishkaCommerce.Plugin.FieldKind`) is not there while the plugin is off
  (`MishkaCommerce.Custom.Fields.of/2`).

  ## Its words

  `name` and `choices` are in the main language of the site, and `texts` has them in the others:
  `[%{"language" => "fa", "name" => "لعاب", "choices" => %{"Oat" => "جو"}}]`. `translated` is about the values: with it each
  record has the text once for each language.

  Saving asks `commerce:fields:before_save` first, with `%{field: field}` as it would be. It needs
  `admin:dashboard:commerce:extend`.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events, AshOban, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.ExtendPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Custom.Fragments.FieldScreen
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Catalogue.Changes.TextLanguages
  alias MishkaCommerce.Catalogue.Validations.OtherTexts
  alias MishkaCommerce.Custom.Changes.{ClearField, Define, InOrder}
  alias MishkaCommerce.Custom.{FieldValue, RecordType}
  alias MishkaCommerce.Events
  alias MishkaCommerce.Resources.Changes.Ask

  @records [:product, :variant, :order, :customer, :collection]
  @places [:editor, :shop, :mail, :filter, :api]
  @said [:name, :choices, :places, :needed, :translated, :texts]
  @given [:record, :key, :kind | @said]
  @needed dgettext_noop("errors", "is required")
  @ask {Ask, question: Events.fields_before_save(), payload: &Define.asked/2, on: :name}

  @doc "The kinds of record a store can add fields to."
  @spec records() :: [atom()]
  def records, do: @records

  @doc "Where a field can show, in the order a page says them."
  @spec places() :: [atom()]
  def places, do: @places

  postgres do
    table "mishka_commerce_fields"
    repo Application.compile_env!(:mishka_cms_core, :repo)
    calculations_to_sql name_key: "lower(name)"
    identity_wheres_to_sql one_of_a_name: "archived_at IS NULL"

    references do
      reference :site, on_delete: :delete

      reference :type,
        on_delete: :delete,
        match_with: [site_id: :site_id],
        match_type: :simple,
        index?: true
    end

    custom_indexes do
      index [:erase_at], where: "erase_at IS NOT NULL", all_tenants?: true
    end
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:add, :master_add, :update, :move_to, :archive, :restore, :erase]
  end

  oban do
    triggers do
      trigger :clear do
        action :system_clear
        where expr(not is_nil(erase_at))
        read_action :system_all
        use_tenant_from_record? true
        queue :commerce
        scheduler_cron "*/10 * * * *"
        max_attempts 5
        worker_module_name MishkaCommerce.Custom.Workers.ClearField
        scheduler_module_name MishkaCommerce.Custom.Schedulers.ClearField
      end
    end
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
    field :key, :string, derives: "sanitize(trim, downcase)"

    sub_field :texts, {:array, :map}, structs: true, authorized_fields: true do
      field :language, :string, enforce: true, derives: "validate(string, not_empty, max_len=35)"

      field :name, :string,
        derives: "sanitize(trim, squish) validate(optional=[string, max_len=40])"

      field :choices, :map, default: %{}
    end
  end

  actions do
    read :read do
      description "Every field of the store, the archived ones too."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :system_all do
      description "The fields of every store, for the job that takes the values of an erased one away."
      multitenancy :allow_global
      pagination keyset?: true, required?: false
    end

    for {name, master?} <- [add: false, master_add: true] do
      create name do
        description "Adds a field at the end of those of its record."
        multitenancy if(master?, do: :allow_global, else: :enforce)
        accept if(master?, do: [:site_id | @given], else: @given)
        allow_nil_input [:key]
        allow_post_action_authorization? true
        validate {TenantContext, require_master: master?}
        validate present(:name), message: @needed
        validate present(:record), message: @needed
        change TenantFromSite
        change {Define, does: :add}
        change @ask
      end
    end

    create :system_add do
      description "The field of a record type on a kind of record (`MishkaCommerce.Custom.RecordType`)."
      accept [:record, :key, :kind, :name, :places, :type_id, :texts, :position]
    end

    update :update do
      description "Another name, other choices or places. The key and the kind stay."
      primary? true
      require_atomic? false
      accept @said
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed

      validate attribute_equals(:type_id, nil),
        where: [changing(:name)],
        message: dgettext_noop("errors", "is that of its record type: change it there")

      change {Define, does: :save}
      change @ask
    end

    update :move_to do
      description "Puts it at the place `to` among the fields of its record, counted from 0."
      require_atomic? false
      accept []
      argument :to, :integer, allow_nil?: false, constraints: [min: 0]
      validate {TenantContext, require_master: false}
      change InOrder
    end

    update :archive do
      description "Takes it out of every form, page and filter. The records keep their values."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}

      validate attribute_equals(:type_id, nil),
        message: dgettext_noop("errors", "goes away with its record type")

      change set_attribute(:archived_at, &DateTime.utc_now/0)
    end

    update :restore do
      description "Brings an archived one back, with the values the records kept."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}

      validate attribute_equals(:erase_at, nil),
        message: dgettext_noop("errors", "is being deleted for good")

      validate attribute_equals(:type_id, nil),
        message: dgettext_noop("errors", "comes back with its record type")

      change set_attribute(:archived_at, nil)
    end

    update :erase do
      description "Deletes an archived field for good. A job takes its values out of the records."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}

      validate attribute_does_not_equal(:archived_at, nil),
        message: dgettext_noop("errors", "is still in use: put it away first")

      change set_attribute(:erase_at, &DateTime.utc_now/0)
      change run_oban_trigger(:clear)
    end

    update :system_place do
      require_atomic? false
      accept [:position]
    end

    update :system_follow do
      description "Follows its record type: its name, and whether it is still picked there."
      require_atomic? false
      accept [:name, :texts, :archived_at, :position]
    end

    update :system_clear do
      description "Takes the values of an erased field out of the records, then the field itself."
      require_atomic? false
      transaction? false
      accept []
      change ClearField
    end

    destroy :system_remove do
      description "The last of an erased field."
      require_atomic? false
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action([
             :system_all,
             :system_add,
             :system_place,
             :system_follow,
             :system_clear,
             :system_remove
           ]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["field", [nil, :site_id], "created"]
    publish_all :create, ["area", "fields", "created"]
    publish_all :update, ["field", [nil, :site_id], "updated"], except: [:system_place]
    publish_all :update, ["area", "fields", "changed"], except: [:system_place]
    publish_all :destroy, ["field", [nil, :site_id], "destroyed"]
    publish_all :destroy, ["area", "fields", "deleted"]
  end

  changes do
    change TextLanguages, on: [:create, :update]
  end

  validations do
    validate OtherTexts, on: [:create, :update], where: [changing(:texts)]

    validate attribute_equals(:erase_at, nil),
      on: [:update],
      where: action_is([:update, :move_to, :archive]),
      message: dgettext_noop("errors", "is being deleted for good")
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :record, :atom do
      allow_nil? false
      public? true
      constraints one_of: @records
      description "What it is a field of."
    end

    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 40

      description "In the main language of the site. One a record, whatever the case of its letters."
    end

    attribute :key, :string do
      allow_nil? false
      public? true
      constraints max_length: 47
      description "What the API, an import and a page of the site name it by. It never changes."
    end

    attribute :kind, :string do
      allow_nil? false
      default "text"
      public? true
      constraints max_length: 80
      description "What a value of it is (`MishkaCommerce.Custom.Kinds`)."
    end

    attribute :sorts_as, :atom do
      allow_nil? false
      default :text
      writable? false
      constraints one_of: [:text, :number]
      description "How the database puts its values in order."
    end

    attribute :choices, {:array, :string} do
      allow_nil? false
      default []
      public? true
      constraints max_length: 60, items: [max_length: 30, trim?: true]
      description "What a value can be, for a choice, in the order a form has them."
    end

    attribute :places, {:array, :atom} do
      allow_nil? false
      default [:editor, :api]
      public? true
      constraints items: [one_of: @places]
      description "Where it shows."
    end

    attribute :needed, :boolean do
      allow_nil? false
      default false
      public? true
      description "Whether a person cannot save a record without a value."
    end

    attribute :translated, :boolean do
      allow_nil? false
      default false
      public? true
      description "Whether a value is said in each language of the site."
    end

    attribute :texts, {:array, :map} do
      allow_nil? false
      default []
      public? true
      constraints max_length: 40
      description "`language`, `name` and `choices` in each other language of the site."
    end

    attribute :position, :integer do
      allow_nil? false
      default 0
      public? true
      description "Its place among the fields of its record, here and in the form."
    end

    attribute :archived_at, :utc_datetime_usec, public?: true
    attribute :erase_at, :utc_datetime_usec, writable?: false

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    belongs_to :type, RecordType do
      attribute_public? true
      description "The record type a field of the kind `record` picks from."
    end

    has_many :values, FieldValue
  end

  calculations do
    calculate :name_key, :string, expr(fragment("lower(?)", name))

    calculate :filled, :map, MishkaCommerce.Custom.Calculations.Filled do
      public? true
      description "How many records have a value in it, and how many there are."
    end
  end

  identities do
    identity :one_per_store, [:id]

    identity :one_key, [:record, :key] do
      message dgettext_noop("errors", "is the key of another field")
    end

    identity :one_of_a_name, [:record, :name_key] do
      where expr(is_nil(archived_at))
      field_names [:name]
      message dgettext_noop("errors", "is the name of another field of these records")
    end
  end

  @doc "What the field is called in `language`: its words there, or the store's own."
  @spec name(map(), String.t()) :: String.t()
  def name(%{name: name} = field, language), do: word(field, language, "name") || name

  @doc "A choice of the field in `language`, or as the store wrote it."
  @spec choice(map(), String.t(), String.t()) :: String.t()
  def choice(field, choice, language),
    do: (word(field, language, "choices") || %{})[choice] || choice

  defp word(%{texts: texts}, language, word) do
    Enum.find_value(texts, fn text ->
      if Map.get(text, "language") == language, do: filled(text[word])
    end)
  end

  defp word(_a_field_of_a_type, _language, _word), do: nil

  defp filled(nothing) when nothing in [nil, ""], do: nil
  defp filled(said), do: said
end
