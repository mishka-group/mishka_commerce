# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Discount do
  @moduledoc """
  A discount of a store: what it gives, who can use it and when it runs. A buyer types one of its codes
  (`MishkaCommerce.Offers.DiscountCode`) or, when it is `automatic`, every cart that fits gets it.

  ## Its state is worked out

  The row keeps what a person decided (`status`: draft, on or paused), its days and its uses. `state` is what
  follows from them at this moment, one word, the same for the list, the page, the checkout and the queries:
  `:draft`, `:ended`, `:used_up`, `:idle`, `:scheduled`, `:off` (paused) or `:on`, the first that holds. So no job has to
  run on time for a discount to start or to end (ADR 0026).

  `:idle` gives nothing: every product and collection it was for is deleted (`for_nothing`), or its segment is
  (`for_nobody`). It never widens by itself to everything (`MishkaCommerce.Offers.Validations.NeverWider`).

  A day is a day of the store's time zone (`MishkaCommerce.Offers.Days`): it starts as `starts_on` begins and ends as
  `ends_on` is over. The two moments are worked out as the days are saved.

  ## Its amounts

  They are in the `currency` of the store on the day it was made, which the store cannot change while it has a
  discount.

  ## Deleted

  `:remove` keeps the row, since orders name it, and takes its codes back so they can be used again
  (`removed_at`). One that runs is paused first.

  The uses are counted by `MishkaCommerce.Offers.take/3` and `give_back/2` alone.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events, AshOban, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.DiscountPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Offers.Fragments.DiscountList
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.{Helpers, Segment}
  alias MishkaCommerce.Catalogue.{Collection, Product}

  alias MishkaCommerce.Offers.Calculations.MonthInDollars

  alias MishkaCommerce.Offers.Changes.{
    AnotherCode,
    Copied,
    DropCodes,
    FirstCode,
    MakeCodes,
    MakeRest,
    OnPurpose,
    Runs,
    TakenBack,
    WhatChanged
  }

  alias MishkaCommerce.Offers.{DiscountCode, DiscountUse}
  alias MishkaCommerce.Offers.Kinds
  alias MishkaCommerce.Offers.Validations.{Gives, NeverWider, OfTheStore}
  alias MishkaCommerce.Resources.Changes.SealSecrets
  alias MishkaCommerce.Store.Changes.InCurrency
  alias MishkaCommerce.Store.Validations.OfStore

  @needed dgettext_noop("errors", "is required")
  @rules [
    :name,
    :percent,
    :amount,
    :buy_count,
    :get_count,
    :data,
    :cart_from,
    :limit_total,
    :once_per_customer,
    :first_order_only,
    :together,
    :segment_id,
    :product_ids,
    :collection_ids,
    :ends_on
  ]
  @fixed [:kind, :automatic]
  @month 30

  postgres do
    table "mishka_commerce_discounts"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :segment, ignore?: true
    end

    check_constraints do
      check_constraint :percent, "discount_percent",
        check: "percent BETWEEN 1 AND 100",
        message: "is not between 1 and 100"

      check_constraint :amount, "discount_amounts",
        check: "(amount).amount > 0 AND (cart_from).amount >= 0",
        message: "is less than nothing"

      check_constraint :amount, "discount_one_currency",
        check: "(amount).currency_code = currency AND (cart_from).currency_code = currency",
        message: "is in another currency than the discount"

      check_constraint :uses_count, "discount_uses_count",
        check: "uses_count >= 0",
        message: "is less than nothing"
    end

    custom_indexes do
      index [:status, :starts_at, :ends_at]
      index [:segment_id]
    end
  end

  events do
    event_log MishkaCommerce.EventLog

    only_actions [
      :create,
      :master_create,
      :duplicate,
      :update,
      :pause,
      :resume,
      :start_now,
      :put_back,
      :make_codes,
      :drop_codes,
      :remove,
      :restore
    ]
  end

  oban do
    triggers do
      trigger :make_rest do
        action :system_make_rest
        read_action :system_waiting
        where expr(codes_waiting > 0 and is_nil(removed_at))
        use_tenant_from_record? true
        lock_for_update? false
        queue :commerce
        scheduler_cron "*/5 * * * *"
        max_attempts 3
        worker_module_name MishkaCommerce.Offers.Workers.MakeRest
        scheduler_module_name MishkaCommerce.Offers.Schedulers.MakeRest
      end
    end
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
  end

  actions do
    read :read do
      description "Every discount of the store, the deleted ones too."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :list do
      description "The store's discounts, without the deleted ones."
      filter expr(is_nil(removed_at))
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :master_list do
      description "The discounts of every store, for a master, without the deleted ones."
      filter expr(is_nil(removed_at))
      multitenancy :bypass
      pagination offset?: true, keyset?: true, required?: false, countable: true
      validate {TenantContext, require_master: true}
    end

    read :system_automatic do
      description "What every cart of the store may get by itself now."
      filter expr(automatic and is_nil(removed_at) and state == :on)
      prepare build(sort: [inserted_at: :asc, id: :asc], limit: 100)
    end

    read :system_lock do
      description "The discount as it is now, with its `state`, held until the transaction ends."
      get_by :id
      prepare build(load: [:state], lock: :for_update)
    end

    read :system_waiting do
      description "The discounts of every store, for the job that makes the codes they wait for."
      multitenancy :allow_global
      pagination keyset?: true, required?: false
    end

    create :create do
      description "Makes a discount, with its code when a buyer types one."
      primary? true
      accept @fixed ++ @rules ++ [:starts_on]
      argument :code, :string, sensitive?: true, constraints: [max_length: 40]
      argument :start, :atom, default: :now, constraints: [one_of: [:now, :later, :draft]]
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
      change {InCurrency, amounts: [:cart_from]}
      validate {OfStore, fields: [:amount, :cart_from]}
      validate Gives
      validate OfTheStore
      change Runs
      change {SealSecrets, attribute: :data, struct: &__MODULE__.data_struct/1}
      change FirstCode
    end

    create :master_create do
      description "Makes a discount in any store, for a master."
      accept [:site_id | @fixed ++ @rules] ++ [:starts_on]
      argument :code, :string, sensitive?: true, constraints: [max_length: 40]
      argument :start, :atom, default: :now, constraints: [one_of: [:now, :later, :draft]]
      validate {TenantContext, require_master: true}
      validate present(:name), message: @needed
      change TenantFromSite
      change {InCurrency, amounts: [:cart_from]}
      validate {OfStore, fields: [:amount, :cart_from]}
      validate Gives
      validate OfTheStore
      change Runs
      change {SealSecrets, attribute: :data, struct: &__MODULE__.data_struct/1}
      change FirstCode
    end

    create :duplicate do
      description "A draft with the same rules, the name \"…, copy\" and a fresh code nobody can guess."
      accept []
      argument :discount_id, :uuid, allow_nil?: false
      validate {TenantContext, require_master: false}
      change Copied
    end

    update :update do
      description "Changes the rules, from the next cart on. The kind stays, and the code too once it is no draft."
      primary? true
      require_atomic? false
      accept @rules ++ [:starts_on]
      argument :new_code, :string, sensitive?: true, constraints: [max_length: 40]
      argument :for_everything, :boolean, allow_nil?: false, default: false
      argument :for_everybody, :boolean, allow_nil?: false, default: false
      validate {TenantContext, require_master: false}
      validate present(:name), message: @needed
      change OnPurpose
      validate NeverWider
      validate {OfStore, fields: [:amount, :cart_from]}
      validate Gives
      validate OfTheStore
      change Runs
      change {SealSecrets, attribute: :data, struct: &__MODULE__.data_struct/1}
      change AnotherCode
      change WhatChanged
    end

    update :pause do
      description "Stops it at the checkout until it is resumed."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      validate attribute_equals(:status, :on)
      change set_attribute(:status, :paused)
    end

    update :resume do
      description "Lets a paused one run again."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      validate attribute_equals(:status, :paused)
      change set_attribute(:status, :on)
    end

    update :start_now do
      description "Starts a draft or one that waits for its day, and keeps its last day."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {Runs, now: true}
    end

    update :put_back do
      description "Undoes `:start_now`: the status and the first day it had."
      require_atomic? false
      accept [:status, :starts_on]
      validate {TenantContext, require_master: false}
      change {Runs, back: true}
    end

    update :make_codes do
      description "Makes many codes at once, each for one order: `PREFIX-` and ten characters nobody can guess. The first 500 now, the others by a job."
      require_atomic? false
      accept []
      argument :prefix, :string, constraints: [max_length: 10]
      argument :count, :integer, allow_nil?: false, constraints: [min: 1, max: 5_000]
      validate {TenantContext, require_master: false}
      change MakeCodes
    end

    update :drop_codes do
      description "Deletes the many codes. Orders that used one keep their price."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change DropCodes
    end

    update :remove do
      description "Deletes it. Orders that used it keep their price and still name it."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {TakenBack, way: :remove}
    end

    update :restore do
      description "Brings a deleted one back with its codes, unless another discount took one of them."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {TakenBack, way: :restore}
    end

    update :system_count do
      description "Adds to the uses, or takes one away: `MishkaCommerce.Offers` alone, with the row locked."
      accept []
      argument :by, :integer, allow_nil?: false, constraints: [min: -1, max: 1]
      change atomic_update(:uses_count, expr(uses_count + ^arg(:by)))
    end

    update :system_make_rest do
      description "Makes the codes it still waits for, batch by batch."
      accept []
      argument :asked_by, :uuid
      require_atomic? false
      transaction? false
      change MakeRest
    end

    update :system_wait do
      description "Adds to the codes it waits for, or takes the ones off that are made, with the row locked."
      accept []
      argument :by, :integer, allow_nil?: false
      change atomic_update(:codes_waiting, expr(codes_waiting + ^arg(:by)))
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action([
             :system_automatic,
             :system_lock,
             :system_count,
             :system_waiting,
             :system_make_rest,
             :system_wait
           ]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["discount", [nil, :site_id], "created"], transform: &Helpers.only_ids/1
    publish_all :create, ["area", "discounts", "created"], transform: &Helpers.only_ids/1
    publish_all :update, ["discount", [nil, :site_id], "updated"], transform: &Helpers.only_ids/1
    publish_all :update, ["area", "discounts", "changed"], transform: &Helpers.only_ids/1
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 60
      description "For the team. An order names the discount by it."
    end

    attribute :kind, :string do
      allow_nil? false
      default "percent"
      public? true
      constraints max_length: 60
      description "What it gives (`MishkaCommerce.Offers.Kinds`)."
    end

    attribute :percent, :integer do
      public? true
      constraints min: 1, max: 100
    end

    attribute :amount, Amount do
      public? true
      constraints min: "0.0001"
      description "What it takes off."
    end

    attribute :buy_count, :integer, public?: true, constraints: [min: 1, max: 100]
    attribute :get_count, :integer, public?: true, constraints: [min: 1, max: 100]

    attribute :data, :map do
      allow_nil? false
      default %{}
      public? true
      sensitive? true
      description "What a plugin's kind keeps, checked by its own struct."
    end

    attribute :currency, :string do
      allow_nil? false
      writable? false
      public? true
      constraints min_length: 3, max_length: 3
    end

    attribute :automatic, :boolean, allow_nil?: false, default: false, public?: true

    attribute :cart_from, Amount do
      allow_nil? false
      public? true
      constraints min: 0, max: Amount.most()
      description "What the items cost together at least, before any discount."
    end

    attribute :limit_total, :integer do
      public? true
      constraints min: 0, max: 100_000
      description "Uses in all, of every code together. Nothing or 0 for no limit."
    end

    attribute :once_per_customer, :boolean, allow_nil?: false, default: true, public?: true
    attribute :first_order_only, :boolean, allow_nil?: false, default: false, public?: true

    attribute :together, :atom do
      allow_nil? false
      default :none
      public? true
      constraints one_of: [:none, :delivery, :any]
      description "Which other discounts count beside it (`MishkaCommerce.Offers.Apply`)."
    end

    attribute :product_ids, {:array, :uuid} do
      allow_nil? false
      default []
      public? true
      constraints max_length: 200
      description "The products it is for. With no product and no collection it is for all."
    end

    attribute :collection_ids, {:array, :uuid} do
      allow_nil? false
      default []
      public? true
      constraints max_length: 200
    end

    attribute :status, :atom do
      allow_nil? false
      default :draft
      public? true
      constraints one_of: [:draft, :on, :paused]
      description "What a person decided. What it comes to is `state`."
    end

    attribute :starts_on, :date, public?: true
    attribute :ends_on, :date, public?: true
    attribute :starts_at, :utc_datetime_usec, public?: true, writable?: false
    attribute :ends_at, :utc_datetime_usec, public?: true, writable?: false

    attribute :uses_count, :integer do
      allow_nil? false
      default 0
      writable? false
      public? true
      constraints min: 0
    end

    attribute :codes_waiting, :integer do
      allow_nil? false
      default 0
      writable? false
      public? true
      constraints min: 0

      description "How many of the many codes a job still has to make (`MishkaCommerce.Offers.MoreCodes`)."
    end

    attribute :removed_at, :utc_datetime_usec, writable?: false

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    belongs_to :segment, Segment do
      attribute_public? true

      description "Only the buyers of it can use the discount. One that is gone leaves it to nobody."
    end

    has_many :codes, DiscountCode
    has_many :uses, DiscountUse

    has_many :uses_of_month, DiscountUse do
      filter expr(is_nil(returned_at) and inserted_at >= ago(^@month, :day))
    end
  end

  calculations do
    calculate :state,
              :atom,
              expr(
                cond do
                  status == :draft -> :draft
                  not is_nil(ends_at) and ends_at <= now() -> :ended
                  not is_nil(limit_total) and uses_count >= limit_total -> :used_up
                  for_nothing or for_nobody -> :idle
                  not is_nil(starts_at) and starts_at > now() -> :scheduled
                  status == :paused -> :off
                  true -> :on
                end
              ) do
      public? true
      constraints one_of: [:draft, :ended, :used_up, :idle, :scheduled, :off, :on]
    end

    calculate :turn,
              :integer,
              expr(
                cond do
                  state == :on -> 0
                  state == :off -> 1
                  state == :idle -> 2
                  state == :scheduled -> 3
                  state == :draft -> 5
                  true -> 4
                end
              ) do
      public? true

      description "Where its state stands in the list: what runs first, what is over and the drafts last."
    end

    calculate :for_nothing,
              :boolean,
              expr(
                (product_ids != [] or collection_ids != []) and
                  not exists(Product, id in parent(product_ids)) and
                  not exists(Collection, id in parent(collection_ids) and is_nil(removed_at))
              ) do
      public? true

      description "Whether it was for some products or collections, and every one of them is deleted."
    end

    calculate :for_nobody, :boolean, expr(not is_nil(segment_id) and not exists(segment, true)) do
      public? true
      description "Whether it was for a segment that is deleted."
    end

    calculate :only_for, :boolean do
      description "Whether it gives nothing without the product or the collection `id`."
      argument :id, :uuid, allow_nil?: false

      calculation expr(
                    (^arg(:id) in product_ids or ^arg(:id) in collection_ids) and
                      not exists(Product, id in parent(product_ids) and id != ^arg(:id)) and
                      not exists(
                        Collection,
                        id in parent(collection_ids) and id != ^arg(:id) and is_nil(removed_at)
                      )
                  )
    end

    calculate :found_by, :boolean do
      description "Whether `text` is in the name or in one of its codes."
      argument :text, :string, allow_nil?: false, constraints: [max_length: 200]

      calculation expr(
                    contains(string_downcase(name), string_downcase(^arg(:text))) or
                      exists(
                        codes,
                        is_nil(retired_at) and holds(text: string_downcase(^arg(:text)))
                      )
                  )
    end

    calculate :month_in_dollars, :term, MonthInDollars do
      description "What it brought and gave away in 30 days, in US dollars, for a master over all stores."
    end

    calculate :has_code, :boolean, expr(exists(codes, is_nil(retired_at) and is_nil(batch)))
    calculate :has_many_codes, :boolean, expr(exists(codes, is_nil(retired_at) and is_batch))
  end

  aggregates do
    first :code, :codes, :code do
      sensitive? true
      filterable? false
      sortable? false
      sort inserted_at: :asc
      filter expr(is_nil(batch) and is_nil(retired_at))
      authorize? false
      multitenancy :bypass
      description "The code a buyer types, not one of the many."
    end

    first :segment_name, :segment, :name do
      authorize? false
      multitenancy :bypass

      description "What its segment is called, for a seller who may not see buyers. Nothing when the segment is gone."
    end

    first :batch, :codes, :batch do
      sort inserted_at: :asc
      filter expr(is_batch and is_nil(retired_at))
      authorize? false
      multitenancy :bypass
      description "What the many codes start with."
    end

    count :batch_count, :codes do
      filter expr(is_batch and is_nil(retired_at))
      authorize? false
      multitenancy :bypass
    end

    count :month_uses, :uses_of_month, authorize?: false, multitenancy: :bypass

    sum :month_sales, :uses_of_month, :sales do
      authorize? false
      multitenancy :bypass
      description "What the orders of 30 days that used it came to. Nothing when there was none."
    end

    sum :month_given, :uses_of_month, :given do
      authorize? false
      multitenancy :bypass
      description "What those buyers did not pay, the delivery too. Nothing when there was none."
    end
  end

  identities do
    identity :one_per_store, [:id]
  end

  @doc "The struct a plugin's kind keeps its fields in, for `SealSecrets`; nil for a built-in kind."
  @spec data_struct(Ash.Changeset.t()) :: module() | nil
  def data_struct(changeset),
    do: changeset |> Ash.Changeset.get_attribute(:kind) |> Kinds.fields(changeset.tenant)
end
