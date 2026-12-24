# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Collection do
  @moduledoc """
  A group of a store's products with a page of its own on the site. One of kind `:hand` holds what a person picked
  (`MishkaCommerce.Catalogue.CollectionItem`), in their order, and a draft waits in it. One of kind `:rule` holds no list: its `rules`
  are worked out over the live products each time somebody looks (`MishkaCommerce.Catalogue.Collections`, ADR 0032).

  ## Its words and its address

  `name` and `note` are in the main language of the site, and `texts` has them in the others:
  `[%{"language" => "fa", "name" => "…", "note" => "…"}]`. The address (`slug`) is made from the name as the collection is made,
  one a store, and stays when it is renamed, so no link breaks.

  ## Where it is seen

  `in_menu` with its `menu_position`, `on_home`, and `hidden`, which is stronger than both: turning one of the two on takes
  `hidden` off. A visitor reads what is not hidden (`:public_read`, `:public_by_slug`), and never the rules.

  ## Many at once

  What is in it and its rules are changed under the row's own lock, so of two people at once neither writes over the other.
  Its names and its note are saved by a form with a `version` (`MishkaCommerce.Resources.Fragments.EditedByPeople`).

  ## Deleting

  `:remove` asks `commerce:collection:before_delete`, and only puts the row away, so `:restore` brings back its products, rules,
  switches and address. The products are never touched. A discount for it gives nothing meanwhile.

  It is announced on the `products` topic (`MishkaCommerce.Topics`), and told as `commerce:collection:created`, `updated` or
  `deleted` with `%{collection: collection}`.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.CataloguePolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Catalogue.Fragments.CollectionList,
      MishkaCommerce.Catalogue.Fragments.CollectionForm,
      MishkaCommerce.Custom.Fragments.OnCollections
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Catalogue.Calculations.CollectionListed

  alias MishkaCommerce.Catalogue.Changes.{
    Address,
    Contents,
    MenuPlace,
    Rules,
    Shown,
    TextLanguages
  }

  alias MishkaCommerce.Catalogue.{CollectionFields, CollectionItem}
  alias MishkaCommerce.Catalogue.Validations.OtherTexts
  alias MishkaCommerce.Custom.Changes.KeepFields
  alias MishkaCommerce.Custom.Helpers.Follow
  alias MishkaCommerce.Events
  alias MishkaCommerce.Resources.Changes.{Ask, Tell}
  alias MishkaCommerce.Resources.Validations.Conditions

  @names ["admin:dashboard:commerce:catalogue", "admin:api:commerce:catalogue"]
  @hidden [:rules, :match, :custom]
  @given [
    :custom,
    :name,
    :note,
    :texts,
    :kind,
    :match,
    :rules,
    :sort,
    :in_menu,
    :on_home,
    :hidden
  ]
  @public [
    :id,
    :site_id,
    :name,
    :note,
    :texts,
    :slug,
    :kind,
    :sort,
    :in_menu,
    :menu_position,
    :on_home,
    :hidden,
    :version,
    :inserted_at,
    :updated_at
  ]
  @sorts [:by_hand, :best, :newest, :price_up, :price_down, :name]
  @most_rules 8
  @needed dgettext_noop("errors", "is required")
  @conditions {Conditions,
               on: :rules,
               most: @most_rules,
               fields: CollectionFields,
               else: dgettext_noop("errors", "needs one to eight rules")}
  @updated {Tell, notice: Events.collection_updated(), payload: :collection}

  postgres do
    table "mishka_commerce_collections"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    custom_statements do
      statement :custom_fields do
        up Follow.up("mishka_commerce_collections", :collection)
        down Follow.down("mishka_commerce_collections")
      end
    end

    calculations_to_sql name_key: "lower(name)"
    identity_wheres_to_sql one_of_a_name: "removed_at IS NULL", one_address: "removed_at IS NULL"

    references do
      reference :site, on_delete: :delete
    end
  end

  events do
    event_log MishkaCommerce.EventLog

    only_actions [
      :create,
      :master_create,
      :update,
      :arrange,
      :show,
      :add_products,
      :take_out,
      :place,
      :add_rule,
      :drop_rule,
      :move_in_menu,
      :remove,
      :restore,
      :save_fields
    ]
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
    field :note, :string, derives: "sanitize(trim, squish)"

    sub_field :texts, {:array, :map}, structs: true, authorized_fields: true do
      field :language, :string, enforce: true, derives: "validate(string, not_empty, max_len=35)"

      field :name, :string,
        derives: "sanitize(trim, squish) validate(optional=[string, max_len=40])"

      field :note, :string,
        derives: "sanitize(trim, squish) validate(optional=[string, max_len=140])"
    end
  end

  actions do
    read :read do
      description "Every collection of the store, the deleted ones too."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :list do
      description "The store's collections, without the deleted ones."
      filter expr(is_nil(removed_at))
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :master_list do
      description "The collections of every store, for a master, without the deleted ones."
      filter expr(is_nil(removed_at))
      multitenancy :bypass_all
      pagination offset?: true, keyset?: true, required?: false, countable: true
      validate {TenantContext, require_master: true}
    end

    read :system_lock do
      description "The collection as it is now, held until the transaction ends."
      get_by :id
      prepare build(lock: :for_update)
    end

    read :public_read do
      description "What a visitor may read: the collections that are not hidden, in the order they were made."
      filter expr(not hidden and is_nil(removed_at))
      pagination offset?: true, keyset?: true, required?: false, countable: true
      prepare build(select: @public, sort: [inserted_at: :asc, id: :asc])
    end

    read :public_menu do
      description "The collections in the menu of the site, in their order there."
      filter expr(in_menu and not hidden and is_nil(removed_at))
      prepare build(select: @public, sort: [menu_position: :asc, id: :asc], limit: 100)
    end

    read :public_by_slug do
      description "The collection at an address, or none."
      get? true
      argument :slug, :string, allow_nil?: false
      filter expr(slug == ^arg(:slug) and not hidden and is_nil(removed_at))
      prepare build(select: @public)
    end

    create :create do
      description "Makes a collection, of products by hand or by a rule."
      primary? true
      accept @given
      argument :product_ids, {:array, :uuid}, constraints: [max_length: 100]
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
      validate @conditions, where: [attribute_equals(:kind, :rule)]
      change Rules
      change Address
      change TextLanguages
      change Shown
      change {Contents, way: :add}
      change {Tell, notice: Events.collection_created(), payload: :collection}
    end

    create :master_create do
      description "Makes a collection in any store, for a master."
      accept [:site_id | @given]
      argument :product_ids, {:array, :uuid}, constraints: [max_length: 100]
      validate {TenantContext, require_master: true}
      validate present(:name), message: @needed
      change TenantFromSite
      validate @conditions, where: [attribute_equals(:kind, :rule)]
      change Rules
      change Address
      change TextLanguages
      change Shown
      change {Contents, way: :add}
      change {Tell, notice: Events.collection_created(), payload: :collection}
    end

    update :update do
      description "Changes its names and the line under them. Its address stays."
      primary? true
      require_atomic? false
      accept [:name, :note, :texts, :custom]
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
      change TextLanguages
      change @updated
    end

    update :arrange do
      description "Changes the order of its products on the site, or whether one rule is enough."
      require_atomic? false
      accept [:sort, :match]
      validate {TenantContext, require_master: false}

      validate attribute_does_not_equal(:sort, :by_hand),
        where: [attribute_equals(:kind, :rule)],
        message: dgettext_noop("errors", "is only for a collection kept by hand")

      change @updated
    end

    update :show do
      description "Puts it in the menu or on the home page, or hides it from the site."
      require_atomic? false
      accept [:in_menu, :on_home, :hidden]
      validate {TenantContext, require_master: false}
      change Shown
      change @updated
    end

    update :add_products do
      description "Adds products at the end, or at a place. One that is in it already stays where it is."
      require_atomic? false
      accept []

      argument :product_ids, {:array, :uuid} do
        allow_nil? false
        constraints min_length: 1, max_length: 100
      end

      argument :at, :integer, constraints: [min: 0]
      validate {TenantContext, require_master: false}
      change {Contents, way: :add}
      change @updated
    end

    update :take_out do
      description "Takes a product out. The product stays as it is."
      require_atomic? false
      accept []
      argument :product_id, :uuid, allow_nil?: false
      validate {TenantContext, require_master: false}
      change {Contents, way: :take_out}
      change @updated
    end

    update :place do
      description "Moves a product to a place in the order, counted from 0."
      require_atomic? false
      accept []
      argument :product_id, :uuid, allow_nil?: false
      argument :to, :integer, allow_nil?: false, constraints: [min: 0]
      validate {TenantContext, require_master: false}
      change {Contents, way: :place}
      change @updated
    end

    update :add_rule do
      description "Adds a rule, at the end or at a place."
      require_atomic? false
      accept []
      argument :rules, {:array, :map}, allow_nil?: false, constraints: [min_length: 1]
      argument :at, :integer, constraints: [min: 0]
      validate {TenantContext, require_master: false}
      change {Rules, way: :add, most: @most_rules}
      change @updated
    end

    update :drop_rule do
      description "Takes a rule away. The last one stays: a collection by a rule needs one."
      require_atomic? false
      accept []
      argument :rule, :map, allow_nil?: false
      validate {TenantContext, require_master: false}
      change {Rules, way: :drop}
      change @updated
    end

    update :move_in_menu do
      description "Moves it to a place in the menu of the site, counted from 0."
      require_atomic? false
      accept []
      argument :to, :integer, allow_nil?: false, constraints: [min: 0]
      validate {TenantContext, require_master: false}
      change MenuPlace
      change @updated
    end

    update :system_renumber do
      description "Gives it the place in the menu another one's move left it with."
      require_atomic? false
      accept [:menu_position]
    end

    update :remove do
      description "Deletes it: its page and its entry in the menu go. The products stay as they are."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change set_attribute(:removed_at, &DateTime.utc_now/0)

      change {Ask,
              question: Events.collection_before_delete(), payload: :collection, on: :removed_at}

      change {Tell, notice: Events.collection_deleted(), payload: :collection}
    end

    update :restore do
      description "Brings a deleted one back with its products, its rules and its address."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change set_attribute(:removed_at, nil)
      change {Tell, notice: Events.collection_created(), payload: :collection}
    end
  end

  policies do
    policy action([:public_read, :public_menu, :public_by_slug]) do
      authorize_if always()
    end

    policy action([:system_lock, :system_renumber]) do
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

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["collection", [nil, :site_id], "created"]
    publish_all :create, ["area", "products", "created"]
    publish_all :update, ["collection", [nil, :site_id], "updated"]
    publish_all :update, ["area", "products", "changed"]
  end

  changes do
    change {KeepFields, record: :collection},
      on: [:create, :update],
      where: negate(action_is(:save_fields))
  end

  validations do
    validate OtherTexts, on: [:create, :update], where: [changing(:texts)]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 40

      description "In the main language of the site. One a store, whatever the case of its letters."
    end

    attribute :note, :string do
      public? true
      constraints max_length: 140
      description "The line under the name."
    end

    attribute :texts, {:array, :map} do
      allow_nil? false
      default []
      public? true
      constraints max_length: 40
      description "`language`, `name` and `note` in each other language of the site."
    end

    attribute :slug, :string do
      allow_nil? false
      public? true
      writable? false
      constraints max_length: 100
      description "Its address, made from the first name it had."
    end

    attribute :kind, :atom do
      allow_nil? false
      default :hand
      public? true
      constraints one_of: [:hand, :rule]
      description "Whether a person picks its products, or it fills itself."
    end

    attribute :match, :atom do
      allow_nil? false
      default :all
      public? true
      filterable? false
      sortable? false
      constraints one_of: [:all, :any]
      description "Whether a product fits every rule, or one is enough."
    end

    attribute :rules, {:array, :map} do
      allow_nil? false
      default []
      public? true
      filterable? false
      sortable? false

      description "`field`, `op` and `value` of each (`MishkaCommerce.Catalogue.CollectionFields`)."
    end

    attribute :custom, :map do
      allow_nil? false
      default %{}
      public? true
      filterable? false
      sortable? false

      description "What it has in the custom fields of the store, by the field's key (`MishkaCommerce.Custom.Field`)."
    end

    attribute :sort, :atom do
      allow_nil? false
      default :by_hand
      public? true
      constraints one_of: @sorts
      description "The order of its products, on the site too."
    end

    attribute :in_menu, :boolean, allow_nil?: false, default: false, public?: true

    attribute :menu_position, :integer do
      allow_nil? false
      default 0
      public? true
      description "Its place among those in the menu."
    end

    attribute :on_home, :boolean, allow_nil?: false, default: false, public?: true
    attribute :hidden, :boolean, allow_nil?: false, default: false, public?: true

    attribute :removed_at, :utc_datetime_usec, writable?: false

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    has_many :items, CollectionItem, sort: [position: :asc]
  end

  calculations do
    calculate :name_key, :string, expr(fragment("lower(?)", name))

    calculate :holds, :boolean do
      description "Whether a person put the product in it."
      argument :product_id, :uuid, allow_nil?: false
      calculation expr(exists(items, product_id == ^arg(:product_id)))
    end

    calculate :found_by, :boolean do
      description "Whether `text` is in its name, in the name in another language or in the line under it."
      argument :text, :string, allow_nil?: false, constraints: [max_length: 200]

      calculation expr(
                    contains(string_downcase(name), string_downcase(^arg(:text))) or
                      contains(string_downcase(note), string_downcase(^arg(:text))) or
                      fragment(
                        "EXISTS (SELECT 1 FROM unnest(?) AS t(words) WHERE position(lower(?) in lower(t.words->>'name')) > 0)",
                        texts,
                        ^arg(:text)
                      )
                  )
    end

    calculate :listed, :map, CollectionListed do
      description "What its card says: how many products it has, the first four of them, and its rules in words."
    end
  end

  aggregates do
    count :items_count, :items do
      authorize? false
      multitenancy :bypass
    end

    count :live_count, :items do
      authorize? false
      multitenancy :bypass
      filter expr(product.status == :live)
    end

    count :left_count, :items do
      authorize? false
      multitenancy :bypass

      filter expr(
               product.status == :live and
                 (product.sold_out_way == :pre_order or not product.sold_out)
             )

      description "The live ones that have something left, for a store that hides what is sold out."
    end

    count :drafts_count, :items do
      authorize? false
      multitenancy :bypass
      filter expr(product.status == :draft)
    end

    count :archived_count, :items do
      authorize? false
      multitenancy :bypass
      filter expr(product.status == :archived)
    end
  end

  identities do
    identity :one_per_store, [:id]

    identity :one_of_a_name, [:name_key] do
      where expr(is_nil(removed_at))
      field_names [:name]
      message dgettext_noop("errors", "is the name of another collection")
    end

    identity :one_address, [:slug] do
      where expr(is_nil(removed_at))
      message dgettext_noop("errors", "is the address of another collection")
    end
  end
end
