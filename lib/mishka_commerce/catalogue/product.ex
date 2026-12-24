# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Product do
  @moduledoc """
  What a store sells. The product is the way in to all its parts: its words in each language
  (`ProductText`), options (`OptionType`), variants (`Variant`), photos (`Photo`), the parts of a set
  (`Bundle`) and the products beside it (`RelatedProduct`).

  ## One save

  `:create` and `:update` take the product's own fields and `content`, its parts as lists
  (`MishkaCommerce.Catalogue.Content`), and write everything in one transaction or nothing. A list that
  is left out stays as it is; one that is given is the whole list.

      MishkaCommerce.create_product(%{
        type: "Drinkware",
        content: %{
          texts: [%{language: "en", name: "Stoneware mug"}],
          options: [%{name: "Size", values: ["250 ml", "350 ml"]}],
          photos: [%{media_id: media.id}]
        }
      }, tenant: site_id, actor: admin)

  makes a draft with two variants, their SKUs and an address. The limits are in
  `MishkaCommerce.Catalogue.Content`.

  A save may take the product off the site in the same write, with `goes_to: :draft`, `:hidden` or `:archived`, so
  a live product can lose its last photo as it becomes a draft. No save sets one live: `:publish` does, and
  `MishkaCommerce.Catalogue.finish/3` calls it once a save is done.

  ## Where it is seen

  `status` is `draft`, `live`, `hidden` or `archived`, and moves only by its own actions, `:publish`,
  `:unpublish`, `:hide`, `:archive` and `:restore`, or by the `goes_to` of a save. A visitor reads `live` alone (the `public_` actions).
  `:publish` needs a name, a photo and a price on each variant, then asks
  `commerce:product:before_publish`, before the transaction. A save of a live product keeps to the same
  three.

  ## What a visitor may ask about

  The tags, the custom fields as they are kept, the kind's data, the draft's step and each language's state are for the store's own people. A
  field policy hides their values, and none of them can be filtered or sorted on, since an answer to a
  filter tells the value as well. `variants` and the other relationships of the admin's are private: a
  page loads them, and no input from outside goes through them. A page that filters on such a field does
  it with a private calculation that takes the text, as `found_by` does.

  ## Two people at once

  Every change counts `version` up and is refused, as a stale record, when the row was changed since it
  was read. A new price of a variant counts the product's up too.

  ## Deleting

  `:destroy` asks `commerce:product:before_delete` and is refused while something holds one of the
  variants, such as an open order (`MishkaCommerce.Catalogue.Holds`), or a set has it as a part.

  ## Real time and notices

  A write is announced on the `products` topic (`MishkaCommerce.Topics`), and told after commit as
  `commerce:product:created`, `updated`, `published` or `deleted` with `%{product: product}`.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub, MishkaCommerce.Catalogue.Notifiers.CountProducts],
    extensions: [AshEvents.Events, AshJsonApi.Resource, AshOban, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.CataloguePolicies,
      MishkaCommerce.Resources.Fragments.OwnTile,
      MishkaCommerce.Catalogue.Fragments.ProductFilters,
      MishkaCommerce.Catalogue.Fragments.ProductAdmin,
      MishkaCommerce.Catalogue.Fragments.ProductForm,
      MishkaCommerce.Storefront.Fragments.OnTheShelves,
      MishkaCommerce.Custom.Fragments.OnProducts
    ]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext

  alias MishkaCommerce.Catalogue.{
    Bundle,
    CollectionItem,
    Content,
    OnSale,
    OptionType,
    Photo,
    ProductText,
    RelatedProduct,
    Sellable,
    Variant
  }

  alias MishkaCommerce.Catalogue.Calculations.{Called, NameIn}

  alias MishkaCommerce.Catalogue.Changes.{
    Duplicate,
    InCollections,
    KeepSellable,
    SaveContent,
    SetLanguage,
    Version
  }

  alias MishkaCommerce.{Amount, Events}
  alias MishkaCommerce.Catalogue.Notifiers.CountProducts
  alias MishkaCommerce.Catalogue.Preparations.InCollection
  alias MishkaCommerce.Catalogue.Validations.{Free, KnownKind, PreOrder, WithinPlan}
  alias MishkaCommerce.Custom.Changes.KeepFields
  alias MishkaCommerce.Custom.Helpers.Follow
  alias MishkaCommerce.Resources.Changes.{Ask, Tell}
  alias MishkaCommerce.Stock.Preparations.OnTheSite
  alias MishkaCommerce.Store.StoreProfile

  @names ["admin:dashboard:commerce:catalogue", "admin:api:commerce:catalogue"]
  @off_the_site [:draft, :hidden, :archived]
  @hidden [:custom, :kind_data, :draft_step, :tags, :language_states]
  @facts [
    :kind,
    :type,
    :customs_code,
    :tax_kind,
    :count_stock,
    :sold_out_way,
    :pre_order_ship_by,
    :pre_order_cap,
    :set_price_way,
    :set_percent_off,
    :related_way,
    :tags,
    :custom,
    :kind_data,
    :draft_step,
    :icon,
    :color
  ]

  postgres do
    table "mishka_commerce_products"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    custom_statements do
      statement :custom_fields do
        up Follow.up("mishka_commerce_products", :product)
        down Follow.down("mishka_commerce_products")
      end
    end

    references do
      reference :site, on_delete: :delete
    end

    custom_indexes do
      index [:status, :inserted_at]
      index [:status, :published_at]
      index [:status, "((price_from).amount)", :id], name: "mishka_commerce_products_price_index"
      index [:type]
      index ["lower(type)"], name: "mishka_commerce_products_type_key_index"
      index [:tags], using: "gin", all_tenants?: true
    end
  end

  json_api do
    type "commerce_product"
  end

  events do
    event_log MishkaCommerce.EventLog

    only_actions [
      :create,
      :master_create,
      :duplicate,
      :update,
      :master_update,
      :set_language,
      :publish,
      :unpublish,
      :hide,
      :archive,
      :restore,
      :save_fields,
      :destroy
    ]
  end

  oban do
    scheduled_actions do
      schedule :count_live, "@reboot" do
        action :system_count_live
        queue :commerce
        max_attempts 3
        worker_module_name MishkaCommerce.Catalogue.Product.CountLiveWorker
      end

      schedule :mend_on_sale, "@reboot" do
        action :system_mend_on_sale
        queue :commerce
        max_attempts 3
        worker_module_name MishkaCommerce.Catalogue.Product.MendOnSaleWorker
      end
    end
  end

  guardedstruct do
    auto_wire true
    field :type, :string, derives: "sanitize(trim, squish)"

    field :customs_code, :string, derives: "sanitize(trim)"
    field :color, :string, derives: "sanitize(trim, downcase)"
  end

  actions do
    read :read do
      description "The store's products."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :whole do
      description "A product with everything its editor shows."
      prepare MishkaCommerce.Catalogue.Preparations.WholeProduct
    end

    read :types do
      description "One product of each type the store has, for the type filter and the picker."
      filter expr(not is_nil(type) and status != :archived)

      prepare build(
                select: [:id, :site_id, :type],
                distinct: [:type],
                distinct_sort: [:type],
                sort: [:type]
              )
    end

    read :public_read do
      description "What a visitor may read: the live products."
      filter expr(status == :live)
      pagination offset?: true, keyset?: true, required?: false, countable: true
      prepare OnTheSite
    end

    read :public_get do
      description "One live product, or none."
      get_by :id
      filter expr(status == :live)
      prepare OnTheSite
    end

    read :public_in_collection do
      description "What a visitor reads on the page of a collection, in its order. None of a hidden or a deleted one."
      argument :slug, :string, allow_nil?: false
      argument :language, :string
      filter expr(status == :live)
      pagination offset?: true, keyset?: true, required?: false, countable: true
      prepare OnTheSite
      prepare InCollection
    end

    create :create do
      description "Makes a draft, with all its parts."
      primary? true
      accept @facts
      argument :content, Content.Type
      argument :collection_ids, {:array, :uuid}, constraints: [max_length: 500]
      argument :goes_to, :atom, constraints: [one_of: @off_the_site]
      validate {TenantContext, require_master: false}
      validate WithinPlan
      change set_attribute(:status, arg(:goes_to)), where: present(:goes_to)
      change SaveContent
      change InCollections
      change {Tell, notice: Events.product_created(), payload: :product}
    end

    create :master_create do
      description "Makes a draft in any store, for a master."
      accept [:site_id | @facts]
      argument :content, Content.Type
      validate {TenantContext, require_master: true}
      validate WithinPlan
      change TenantFromSite
      change SaveContent
      change {Tell, notice: Events.product_created(), payload: :product}
    end

    create :duplicate do
      description "Makes a draft copy of a product, its SKUs ending in -COPY."
      accept []
      argument :product_id, :uuid, allow_nil?: false
      argument :content, Content.Type, public?: false
      validate {TenantContext, require_master: false}
      validate WithinPlan
      change Duplicate
      change SaveContent
      change {Tell, notice: Events.product_created(), payload: :product}
    end

    update :update do
      description "Saves a product with what is given of its parts."
      primary? true
      require_atomic? false
      accept @facts
      argument :content, Content.Type
      argument :collection_ids, {:array, :uuid}, constraints: [max_length: 500]
      argument :goes_to, :atom, constraints: [one_of: @off_the_site]
      validate {TenantContext, require_master: false}
      validate {Free, from: :sets}, where: argument_equals(:goes_to, :archived)

      validate WithinPlan,
        where: [
          attribute_equals(:status, :archived),
          argument_in(:goes_to, @off_the_site -- [:archived])
        ]

      change set_attribute(:status, arg(:goes_to)), where: present(:goes_to)
      change Version
      change SaveContent
      change InCollections
      change KeepSellable
      change {Tell, notice: Events.product_updated(), payload: :product}
    end

    update :master_update do
      description "Saves a product of any store, for a master."
      require_atomic? false
      multitenancy :bypass
      accept @facts
      argument :content, Content.Type
      validate {TenantContext, require_master: true}
      change TenantFromSite
      change Version
      change SaveContent
      change KeepSellable
      change {Tell, notice: Events.product_updated(), payload: :product}
    end

    update :set_language do
      description "Shows a language of the product, or takes it back to a draft."
      require_atomic? false
      argument :language, :string, allow_nil?: false
      argument :state, :atom, allow_nil?: false, constraints: [one_of: [:live, :draft]]
      validate {TenantContext, require_master: false}
      change Version
      change SetLanguage
      change {Tell, notice: Events.product_updated(), payload: :product}
    end

    update :publish do
      description "Sets a product live."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}

      validate attribute_in(:status, [:draft, :hidden]),
        message: dgettext_noop("errors", "goes live from a draft or a hidden product only")

      change set_attribute(:status, :live)
      change set_attribute(:published_at, &DateTime.utc_now/0)
      change set_attribute(:draft_step, nil)
      change Version

      change {Ask,
              question: Events.product_before_publish(), payload: &Sellable.asked/2, on: :status}

      change KeepSellable
      change {Tell, notice: Events.product_published(), payload: :product}
    end

    update :unpublish do
      description "Takes a product back to a draft."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}

      validate attribute_does_not_equal(:status, :archived),
        message: dgettext_noop("errors", "is archived: bring it back first")

      change set_attribute(:status, :draft)
      change Version
      change {Tell, notice: Events.product_updated(), payload: :product}
    end

    update :hide do
      description "Keeps a product off the shop, and out of the drafts."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}

      validate attribute_does_not_equal(:status, :archived),
        message: dgettext_noop("errors", "is archived: bring it back first")

      change set_attribute(:status, :hidden)
      change Version
      change {Tell, notice: Events.product_updated(), payload: :product}
    end

    update :archive do
      description "Puts a product away. Its orders and reports keep it."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      validate {Free, from: :sets}
      change set_attribute(:status, :archived)
      change Version
      change {Tell, notice: Events.product_updated(), payload: :product}
    end

    update :restore do
      description "Brings an archived product back, as a draft."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}

      validate attribute_equals(:status, :archived),
        message: dgettext_noop("errors", "is not archived")

      validate WithinPlan
      change set_attribute(:status, :draft)
      change Version
      change {Tell, notice: Events.product_updated(), payload: :product}
    end

    action :system_count_live do
      description "Puts every store's number of live products beside the menu entry, once a node starts."

      run fn _input, _context ->
        CountProducts.count_all()
        :ok
      end
    end

    action :system_mend_on_sale do
      description "Sets right what every store's products keep of their stock and prices, once a node starts."
      run fn _input, _context -> OnSale.mend_all() end
    end

    update :system_on_sale do
      description "Writes what the product keeps of its variants (`MishkaCommerce.Catalogue.OnSale`)."
      require_atomic? false
      accept []
      skip_global_validations? true
      change atomic_update(:sold_out, expr(sold_out_now))
      change atomic_update(:price_from, expr(price_from_now))
      change atomic_update(:on_sale_variants, expr(on_sale_now))
      change atomic_update(:low_variants, expr(low_now))
      change atomic_update(:sold_out_variants, expr(gone_now))
      change atomic_update(:updated_at, expr(updated_at))
    end

    update :system_touch do
      description "Counts the version up after one of its variants changed on its own, or its price followed a part's."
      require_atomic? false
      accept []
      change atomic_update(:version, expr(version + 1))
      change {Tell, notice: Events.product_updated(), payload: :product}
    end

    destroy :destroy do
      description "Deletes a product with its parts, when nothing holds it."
      primary? true
      require_atomic? false
      validate {TenantContext, require_master: false}
      validate {Free, from: :all}
      change Version
      change {Ask, question: Events.product_before_delete(), payload: :product, on: :status}
      change {Tell, notice: Events.product_deleted(), payload: :product}
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action([:public_read, :public_get, :public_in_collection]) do
      authorize_if always()
    end

    policy action([:system_touch, :system_on_sale, :system_mend_on_sale, :system_count_live]) do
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

    publish_all :create, ["product", [nil, :site_id], "created"]
    publish_all :create, ["area", "products", "created"]
    publish_all :update, ["product", [nil, :site_id], "updated"]
    publish_all :update, ["area", "products", "changed"]
    publish_all :destroy, ["product", [nil, :site_id], "deleted"]
    publish_all :destroy, ["area", "products", "deleted"]
  end

  changes do
    change {KeepFields, record: :product},
      on: [:create, :update],
      where: negate(action_is([:duplicate, :save_fields]))
  end

  validations do
    validate KnownKind, on: [:create, :update], where: [changing(:kind)]
    validate PreOrder, on: [:create, :update]

    validate match(:customs_code, ~r/^[0-9.]{4,14}$/),
      where: [present(:customs_code), changing(:customs_code)],
      message: dgettext_noop("errors", "is 4 to 14 digits, such as 6912.00")
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :kind, :string do
      allow_nil? false
      default "physical"
      public? true
      constraints max_length: 80
      description "What a line of it is once it is paid (`MishkaCommerce.Plugin.ProductKind`)."
    end

    attribute :status, :atom do
      allow_nil? false
      default :draft
      public? true
      constraints one_of: [:draft, :live, :hidden, :archived]
    end

    attribute :type, :string do
      public? true
      constraints max_length: 60
      description "The store's own word for what it is, such as Drinkware."
    end

    attribute :customs_code, :string do
      public? true
      description "Its HS code, for a parcel that crosses a border."
    end

    attribute :tax_kind, :string do
      allow_nil? false
      default "standard"
      public? true
      constraints max_length: 40
      description "How it is taxed. `none` is not."
    end

    attribute :count_stock, :boolean do
      allow_nil? false
      default true
      public? true
      description "Whether its stock is counted. One that is not is never sold out."
    end

    attribute :sold_out_way, :atom do
      allow_nil? false
      default :stop
      public? true
      constraints one_of: [:stop, :pre_order, :tell_me]

      description "What a buyer can do at no stock: nothing, order ahead, or ask to be told."
    end

    attribute :sold_out, :boolean do
      allow_nil? false
      default false
      writable? false

      description "Whether every variant it sells is sold out (`MishkaCommerce.Catalogue.OnSale`)."
    end

    attribute :price_from, Amount do
      public? true
      writable? false
      description "The least price of a variant it sells (`MishkaCommerce.Catalogue.OnSale`)."
    end

    attribute :on_sale_variants, :integer do
      allow_nil? false
      default 0
      writable? false
      description "How many variants it sells (`MishkaCommerce.Catalogue.OnSale`)."
    end

    attribute :low_variants, :integer do
      allow_nil? false
      default 0
      writable? false

      description "How many variants it sells are low or sold out (`MishkaCommerce.Catalogue.OnSale`)."
    end

    attribute :sold_out_variants, :integer do
      allow_nil? false
      default 0
      writable? false
      description "How many variants it sells are sold out (`MishkaCommerce.Catalogue.OnSale`)."
    end

    attribute :pre_order_ship_by, :date, public?: true

    attribute :pre_order_cap, :integer do
      public? true
      constraints min: 1, max: 99_999
      description "The most units sold ahead, no limit when left out."
    end

    attribute :set_price_way, :atom do
      allow_nil? false
      default :own
      public? true
      constraints one_of: [:own, :parts]
      description "Whether a set has a price of its own, or follows its parts."
    end

    attribute :set_percent_off, :integer do
      allow_nil? false
      default 10
      public? true
      constraints min: 0, max: 90
      description "What a set that follows its parts takes off their sum."
    end

    attribute :related_way, :atom do
      allow_nil? false
      default :shop
      public? true
      constraints one_of: [:shop, :hand]
      description "Whether the shop chooses the products beside it, or a person did."
    end

    attribute :tags, {:array, :string} do
      allow_nil? false
      default []
      public? true
      filterable? false
      sortable? false
      constraints max_length: 50, items: [max_length: 40]
    end

    attribute :custom, :map do
      allow_nil? false
      default %{}
      public? true
      filterable? false
      sortable? false

      description "What it has in the custom fields of the store, by the field's key (`MishkaCommerce.Custom.Field`). A visitor reads `shop_fields`."
    end

    attribute :kind_data, :map do
      allow_nil? false
      default %{}
      public? true
      filterable? false
      sortable? false
      description "What its kind keeps for it, checked by the kind's own struct."
    end

    attribute :draft_step, :integer do
      public? true
      filterable? false
      sortable? false
      constraints min: 1, max: 20
      description "Where a person left the making of it. Nothing once it was live."
    end

    attribute :published_at, :utc_datetime_usec do
      public? true
      description "When it last went live."
    end

    attribute :version, :integer do
      allow_nil? false
      default 1
      public? true
      description "Counts its changes, so two people never write over each other."
    end

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    has_one :store, StoreProfile do
      source_attribute :site_id
      destination_attribute :site_id
    end

    has_many :texts, ProductText, public?: true
    has_many :options, OptionType, public?: true, sort: [position: :asc]
    has_many :variants, Variant, sort: [position: :asc]
    has_many :photos, Photo, public?: true, sort: [position: :asc]
    has_many :parts, Bundle, public?: true, sort: [position: :asc]
    has_many :related, RelatedProduct, public?: true, sort: [position: :asc]

    has_one :main_photo, Photo do
      public? true
      from_many? true
      sort position: :asc
    end

    has_many :shelf, MishkaCommerce.Stock.Shelf do
      filter expr(active)
    end

    has_many :collection_items, CollectionItem

    has_many :public_texts, ProductText, read_action: :public_read, public?: true
    has_many :public_options, OptionType, read_action: :public_read, public?: true

    has_many :public_variants, Variant do
      public? true
      read_action :public_read
      filterable? false
      sortable? false
    end

    has_many :public_photos, Photo, read_action: :public_read, public?: true
    has_many :public_parts, Bundle, read_action: :public_read, public?: true
    has_many :public_related, RelatedProduct, read_action: :public_read, public?: true

    has_one :public_main_photo, Photo do
      public? true
      from_many? true
      read_action :public_read
      sort position: :asc
    end
  end

  calculations do
    calculate :price_from_worth, :decimal, expr(price_from[:amount]) do
      description "What `price_from` is as a number, for a sort: every price of a store is in one currency."
    end

    calculate :name_in, :string, NameIn do
      description "The name in `language`, else the first there is, for a list and its sort. The order is the database's, not the language's own."
      argument :language, :string, allow_nil?: false
    end

    calculate :is_tagged, :boolean do
      description "Whether it has the tag, however its letters are written."
      argument :tag, :string, allow_nil?: false, constraints: [max_length: 200]

      calculation expr(
                    fragment(
                      "EXISTS (SELECT 1 FROM unnest(?) AS t(tag) WHERE lower(t.tag) = lower(?))",
                      tags,
                      ^arg(:tag)
                    )
                  )
    end

    calculate :sold_lately, :integer do
      description """
      What the store `site_id` sent of it in the last 30 days, counted down as the shelf does: the least is the best. The sales
      of the store are added up once and not once for each product, so a store of a hundred thousand products is put in order.
      """

      argument :site_id, :uuid, allow_nil?: false

      calculation expr(
                    fragment(
                      """
                      coalesce(((
                        SELECT jsonb_object_agg(s.product_id, s.sold) FROM (
                          SELECT v.product_id, sum(m.quantity) AS sold
                          FROM mishka_commerce_stock_moves m
                          JOIN mishka_commerce_variants v ON v.site_id = m.site_id AND v.id = m.variant_id
                          WHERE m.site_id = ? AND m.kind = 'sold' AND m.inserted_at > ?
                          GROUP BY v.product_id
                        ) s
                      ) ->> ?::text)::bigint, 0)
                      """,
                      type(^arg(:site_id), :uuid),
                      ago(30, :day),
                      id
                    )
                  )
    end

    calculate :place_in, :integer do
      description "Its place in a collection kept by hand."
      argument :collection_id, :uuid, allow_nil?: false

      calculation expr(
                    first(collection_items,
                      field: :position,
                      query: [filter: expr(collection_id == ^arg(:collection_id))],
                      authorize?: false
                    )
                  )
    end

    calculate :called, :boolean, Called do
      description "Whether `text` is in the words of any language, or in the type."
      argument :text, :string, allow_nil?: false, constraints: [max_length: 200]
    end

    calculate :found_by, :boolean do
      description "Whether `text` is in the words of any language, the type, a SKU or an option's value."
      argument :text, :string, allow_nil?: false, constraints: [max_length: 200]

      calculation expr(
                    called(text: ^arg(:text)) or
                      exists(
                        variants,
                        contains(string_downcase(sku), string_downcase(^arg(:text))) or
                          fragment(
                            "EXISTS (SELECT 1 FROM jsonb_each_text(?) AS o(k, v) WHERE position(lower(?) in lower(o.v)) > 0)",
                            option_values,
                            ^arg(:text)
                          )
                      )
                  )
    end

    calculate :look, :struct, {MishkaCommerce.Catalogue.Calculations.Look, of: :product} do
      public? true
      filterable? false
      sortable? false
      constraints instance_of: MishkaCommerce.Catalogue.Look
      description "Its photo, or its tile: what every page draws of it."
    end

    calculate :collections, {:array, :map}, MishkaCommerce.Catalogue.Calculations.CollectionsOf do
      description "The collections it is in now, by hand and by a rule."
    end

    calculate :known_as,
              :string,
              expr(string_downcase(string_join([string_join(names, " "), type], " "))) do
      description "What a picker of a product searches in: its name in every language, and its type."
    end

    calculate :runs_low, :boolean, expr(low_variants > 0) do
      description "Whether a variant it sells is low or sold out."
    end

    calculate :on_sale_now, :integer, expr(count(shelf, authorize?: false)) do
      description "What `on_sale_variants` comes to."
    end

    calculate :low_now,
              :integer,
              expr(
                if(count_stock,
                  do: count(shelf, query: [filter: expr(state != :in_stock)], authorize?: false),
                  else: 0
                )
              ) do
      description "What `low_variants` comes to, worked out from the stock."
    end

    calculate :gone_now,
              :integer,
              expr(
                if(count_stock,
                  do: count(shelf, query: [filter: expr(state == :sold_out)], authorize?: false),
                  else: 0
                )
              ) do
      description "What `sold_out_variants` comes to, worked out from the stock."
    end

    calculate :sold_out_now,
              :boolean,
              expr(count_stock and exists(shelf, true) and not exists(shelf, state != :sold_out)) do
      description "What `sold_out` comes to, worked out from the stock."
    end

    calculate :language_states, :map, MishkaCommerce.Catalogue.Calculations.LanguageStates do
      public? true
      filterable? false
      sortable? false
      description "`live`, `draft` or `not_translated` for each language of the site."
    end
  end

  aggregates do
    count :variant_count, :variants

    list :names, :texts, :name do
      authorize? false
    end

    first :charged_in, :store, :currency do
      authorize? false
      multitenancy :bypass
      description "The currency its prices are in: its store's."
    end

    first :price_from_now, :variants, :price do
      filter expr(active and not is_nil(price))
      sort price: :asc
      authorize? false
      description "What `price_from` comes to, worked out from the variants."
    end

    first :price_to, :variants, :price do
      public? true
      filter expr(active and not is_nil(price))
      sort price: :desc
      authorize? false
    end

    exists :is_set, :parts, public?: true, authorize?: false

    exists :asked_for, [:shelf, :requests] do
      authorize? false
      multitenancy :bypass
      description "Whether buyers asked to be told when it is back."
    end
  end

  identities do
    identity :one_per_store, [:id]
  end
end
