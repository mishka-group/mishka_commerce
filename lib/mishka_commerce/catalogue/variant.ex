# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Variant do
  @moduledoc """
  One sellable version of a product: its SKU, price, cost, barcode and weight. `option_values` names its
  value of each option of the product, `%{"Size" => "250 ml"}`, and is empty for a product with none. A
  product always has at least one variant, and at most 24.

  Money is in the store's currency (`MishkaCommerce.Amount`), and its three amounts never are in two. A price may be missing while the
  product is a draft; a product is live with a price on every variant it sells. A variant that is not
  `active` stays with its history and is not for sale.

  ## What a visitor never gets

  `cost`, `low_from`, `kind_data` and `custom` are for who holds `admin:dashboard:commerce:catalogue` in this
  store, whatever action or relationship reads the row (`field_policies`). A visitor's reads leave
  them out too (`:public_read`, `:public_by_ids`).

  ## Writes

  The product's save writes its variants. `:reprice` and `:set_low_mark` change one from a list, and
  each is refused when somebody else changed the variant since it was read (`version`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshEvents.Events, AshJsonApi.Resource, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.CataloguePolicies,
      MishkaCommerce.Catalogue.Fragments.Part,
      MishkaCommerce.Catalogue.Fragments.ProductFilters,
      MishkaCommerce.Catalogue.Fragments.VariantAdmin,
      MishkaCommerce.Custom.Fragments.OnVariants
    ]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.Calculations.PriceMinor
  alias MishkaCommerce.Catalogue.Changes.{LowMoved, PriceMoved, Version}
  alias MishkaCommerce.Catalogue.Validations.{CompareAt, OwnPrice}
  alias MishkaCommerce.Custom.Helpers.Follow
  alias MishkaCommerce.Store.Validations.OfStore

  @names ["admin:dashboard:commerce:catalogue", "admin:api:commerce:catalogue"]
  @range [min: "0.0001", max: Amount.most()]
  @hidden [:cost, :low_from, :kind_data, :custom]
  @public [
    :id,
    :site_id,
    :product_id,
    :sku,
    :option_values,
    :price,
    :compare_at,
    :barcode,
    :weight_grams,
    :position,
    :active,
    :version,
    :inserted_at,
    :updated_at
  ]
  @fields [
    :sku,
    :option_values,
    :price,
    :compare_at,
    :cost,
    :barcode,
    :weight_grams,
    :low_from,
    :position,
    :active,
    :kind_data,
    :custom
  ]

  postgres do
    table "mishka_commerce_variants"

    custom_statements do
      statement :custom_fields do
        up Follow.up("mishka_commerce_variants", :variant)
        down Follow.down("mishka_commerce_variants")
      end
    end

    calculations_to_sql sku_key: "lower(sku)"

    check_constraints do
      check_constraint :price, "variant_amounts",
        check: "price IS NULL OR (price).amount > 0",
        message: "must be more than 0"

      check_constraint :price, "variant_most",
        check:
          "(price).amount <= #{Amount.most()} AND (compare_at).amount <= #{Amount.most()} AND (cost).amount <= #{Amount.most()}",
        message: "is more than a price can be"

      check_constraint :compare_at, "variant_one_currency",
        check:
          "(compare_at).currency_code = (price).currency_code AND (cost).currency_code = (price).currency_code",
        message: "is in another currency than the price"
    end

    references do
      reference :public_product,
        on_delete: :delete,
        match_with: [site_id: :site_id],
        match_type: :full
    end

    custom_indexes do
      index [:barcode], where: "barcode IS NOT NULL"

      index [:product_id, "((price).amount)"],
        where: "active",
        name: "mishka_commerce_variants_price_index"
    end
  end

  events do
    event_log MishkaCommerce.EventLog

    only_actions [
      :create,
      :update,
      :destroy,
      :reprice,
      :set_low_mark,
      :save_fields,
      :system_follow_parts
    ]
  end

  json_api do
    type "commerce_variant"
  end

  guardedstruct do
    auto_wire true

    field :sku, :string, derives: "sanitize(trim, squish)"
    field :barcode, :string, derives: "sanitize(trim) validate(optional=[string, max_len=64])"
  end

  actions do
    create :create do
      description "Adds a variant."
      primary? true
      accept [:product_id | @fields]
    end

    update :update do
      description "Changes a variant, from its product's save."
      primary? true
      require_atomic? false
      accept @fields
      change Version
    end

    update :reprice do
      description "Changes the price of one variant, from a list."
      require_atomic? false
      accept [:price, :compare_at]
      validate present(:price)
      validate OwnPrice
      validate {TenantContext, require_master: false}
      change Version
      change PriceMoved
    end

    update :set_low_mark do
      description "Changes the number a variant counts as low on stock from."
      require_atomic? false
      accept [:low_from]
      validate {TenantContext, require_master: false}
      change Version
      change LowMoved
    end

    update :system_follow_parts do
      description "Gives a set the price its parts come to."
      require_atomic? false
      accept [:price, :compare_at]
      change Version
    end

    read :public_read do
      description "What a visitor may read: the variants on sale of the live products."
      filter expr(active and not is_nil(price) and product.status == :live)
      prepare build(select: @public, sort: [:position])
    end

    read :public_by_ids do
      description "The variants on sale among `ids`, for a cart: one query for all of them."
      argument :ids, {:array, :uuid}, allow_nil?: false

      filter expr(id in ^arg(:ids) and active and not is_nil(price) and product.status == :live)

      prepare build(select: @public)
    end
  end

  policies do
    policy action([:public_read, :public_by_ids]) do
      authorize_if always()
    end

    policy action(:system_follow_parts) do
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

  preparations do
    prepare build(load: [:price_minor]), where: action_is([:read, :public_read, :master_read])
  end

  validations do
    validate CompareAt
    validate {OfStore, fields: [:price, :compare_at, :cost]}
  end

  attributes do
    attribute :sku, :string do
      allow_nil? false
      public? true
      constraints max_length: 64
      description "One a store, whatever the case of its letters."
    end

    attribute :option_values, :map do
      allow_nil? false
      default %{}
      public? true
      description "Its value of each option, by the option's name."
    end

    attribute :price, Amount do
      public? true
      constraints @range
    end

    attribute :compare_at, Amount do
      public? true
      constraints @range
      description "The price before, shown struck through. Higher than the price, or nothing."
    end

    attribute :cost, Amount do
      public? true
      filterable? false
      sortable? false
      constraints min: 0, max: Amount.most()
      description "What it costs the store. Never shown to a visitor."
    end

    attribute :barcode, :string, public?: true

    attribute :weight_grams, :integer do
      public? true
      constraints min: 0, max: 10_000_000
    end

    attribute :low_from, :integer do
      allow_nil? false
      default 5
      public? true
      filterable? false
      sortable? false
      constraints min: 0, max: 99_999
      description "Its stock is low from this many units down."
    end

    attribute :position, :integer do
      allow_nil? false
      default 0
      public? true
    end

    attribute :active, :boolean do
      allow_nil? false
      default true
      public? true
    end

    attribute :kind_data, :map do
      allow_nil? false
      default %{}
      public? true
      filterable? false
      sortable? false
      description "What the product's kind keeps for it (`MishkaCommerce.Plugin.ProductKind`)."
    end

    attribute :custom, :map do
      allow_nil? false
      default %{}
      public? true
      filterable? false
      sortable? false

      description "What it has in the custom fields of the store, by the field's key (`MishkaCommerce.Custom.Field`)."
    end

    attribute :version, :integer do
      allow_nil? false
      default 1
      public? true
      description "Counts its changes, so two people never write over each other."
    end
  end

  relationships do
    belongs_to :public_product, MishkaCommerce.Catalogue.Product do
      source_attribute :product_id
      define_attribute? false
      read_action :public_read
      public? true
      filterable? false
      sortable? false
    end

    has_one :shelf, MishkaCommerce.Stock.Shelf do
      source_attribute :id
      destination_attribute :id
    end

    has_many :in_sets, MishkaCommerce.Catalogue.Bundle do
      destination_attribute :part_variant_id
    end
  end

  calculations do
    calculate :name_in, :string, expr(product.name_in(language: ^arg(:language))) do
      description "The name of its product in `language`, for a sort."
      argument :language, :string, allow_nil?: false
    end

    calculate :known_as,
              :string,
              expr(string_downcase(string_join([product.known_as, sku], " "))) do
      description "What a picker of a variant searches in: what its product is known as, and its SKU."
    end

    calculate :price_worth, :decimal, expr(price[:amount]) do
      description "Its price as a number, for a sort: every price of a store is in one currency."
    end

    calculate :price_minor, :integer, PriceMinor do
      description "Its price in the smallest unit, for the orders until they keep amounts themselves."
    end

    calculate :charged_in, :string, expr(product.charged_in) do
      description "The currency its price is in: its store's."
    end

    calculate :options_label, :string, MishkaCommerce.Catalogue.Calculations.OptionsLabel do
      argument :language, :string

      description "Its values on one line, in the order of the product's options, in the words of `language` when it is given."
    end

    calculate :look, :struct, {MishkaCommerce.Catalogue.Calculations.Look, of: :variant} do
      public? true
      filterable? false
      sortable? false
      constraints instance_of: MishkaCommerce.Catalogue.Look
      description "Its photo, or its tile: what every page draws of it."
    end

    calculate :units_left, :integer, expr(shelf.to_sell)
    calculate :sku_key, :string, expr(fragment("lower(?)", sku))

    calculate :stock_note, :atom, MishkaCommerce.Stock.Calculations.Note do
      public? true
      filterable? false
      sortable? false
      constraints one_of: [:in_stock, :few_left, :sold_out, :pre_order, :tell_me]
      description "What a visitor is told of its stock, never the number."
    end
  end

  identities do
    identity :one_per_store, [:id]

    identity :unique_sku, [:sku_key] do
      field_names [:sku]
      message dgettext_noop("errors", "another variant of this store has this SKU")
    end

    identity :unique_option_values, [:product_id, :option_values] do
      message dgettext_noop("errors", "is there twice")
    end
  end
end
