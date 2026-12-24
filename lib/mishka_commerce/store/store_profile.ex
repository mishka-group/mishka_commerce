# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.StoreProfile do
  @moduledoc """
  What a site is as a store: one row a site, made when Commerce is installed on it
  (`MishkaCommerce.Provision`). It holds what is printed (the legal name, the address, the phone), what
  every amount and date is counted in (the currency, the time zone, the weights), the order numbers, and
  whether the store sells (`state`).

  A plain switch or number of the store is a setting, not a column (ADR 0010,
  `MishkaCommerce.Settings`).

  The `last_..._number` counters move only by an atomic update inside the action that uses the number
  (`:system_next_number`), so two orders never get one. No action accepts them, and no page is told: an order that is placed is
  its own news.

  ## What a person changes

    * `:update`, the details;
    * `:renumber`, the prefix of the next order numbers;
    * `:set_goal`, what the store wants to sell in a month;
    * `:change_currency`, only while the store holds no amount in the old one
      (`MishkaCommerce.Store.Validations.NoAmounts`): a store has one currency, and every
      amount in it has that one beside it;
    * `:pause` and `:open`, whether it sells. The plugins are asked before a pause
      (`commerce:store:before_pause`) and told of both (`commerce:store:paused`, `commerce:store:opened`).

  A profile is only ever made by the install (`:install`), which makes the permissions with it, so there
  is no create form and no create for a master.

  `:system_set_up` gives a store everything at once and opens it, once: a store that is open is refused,
  since its amounts are already in a currency. No person holds it; the sample world and the test kit
  call it as the system.

  Anybody may read a store's currency, time zone, weights and tile and whether it sells, which the shop's pages
  need (`:public_current`). The rest needs `admin:dashboard:commerce:settings`.

  ## Real time

  A write is announced as `commerce:store_profile:created|updated`, for one site too
  (`commerce:store_profile:<site_id>:...`), and on the `store` topic (`MishkaCommerce.Topics`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events, GuardedStruct.AshResource, MishkaGervaz.Resource],
    fragments: [
      MishkaCommerce.Resources.Fragments.SettingsPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople,
      MishkaCommerce.Resources.Fragments.OwnTile
    ]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Layouts.SidebarStatus
  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.{Amount, Events}
  alias MishkaCommerce.Helpers.{Currencies, TimeZones}
  alias MishkaCommerce.Resources.Calculations.OwnLook
  alias MishkaCommerce.Resources.Changes.{Ask, Tell}
  alias MishkaCommerce.Store.Validations.{NoAmounts, OfStore}
  alias MishkaCommerceWeb.FieldTypes.{Color, Countries, IconPick}
  alias MishkaCommerceWeb.FormTemplates.TypedPick

  @details [:legal_name, :address, :home_country, :phone, :weight_unit, :time_zone, :color, :icon]
  @facts @details ++ [:currency, :order_prefix, :plan, :goal]
  @needed dgettext_noop("errors", "is required")
  @names ["admin:dashboard:commerce:settings", "admin:api:commerce:settings"]
  @hidden [
    :legal_name,
    :address,
    :phone,
    :home_country,
    :order_prefix,
    :last_order_number,
    :last_test_number,
    :last_invoice_number,
    :last_credit_note_number,
    :paused_reason,
    :goal,
    :plan,
    :coming_plan
  ]
  @public [
    :id,
    :site_id,
    :currency,
    :time_zone,
    :weight_unit,
    :state,
    :version,
    :inserted_at,
    :updated_at,
    :color,
    :icon
  ]

  postgres do
    table "mishka_commerce_store_profiles"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end

    check_constraints do
      check_constraint :goal, "store_profile_goal",
        check: "(goal).currency_code = currency AND (goal).amount >= 0",
        message: "is in another currency than the store charges in"
    end
  end

  events do
    event_log MishkaCommerce.EventLog

    only_actions [
      :install,
      :update,
      :master_update,
      :system_set_up,
      :renumber,
      :set_goal,
      :change_currency,
      :pause,
      :open
    ]
  end

  guardedstruct do
    auto_wire true

    field :color, :string, derives: "sanitize(trim, downcase)"

    field :legal_name, :string,
      derives: "sanitize(trim, squish) validate(optional=[string, max_len=80])"

    field :address, :string, derives: "sanitize(trim) validate(optional=[string, max_len=200])"

    field :phone, :string,
      derives: "sanitize(trim, squish) validate(optional=[string, max_len=24])"

    field :order_prefix, :string,
      derives: "sanitize(trim, upcase) validate(optional=[string, regex=^[A-Z0-9]{2,4}$])"

    field :currency, :string, validator: {Currencies, :valid}
    field :home_country, :string, validator: {Countries, :valid}
    field :time_zone, :string, validator: {TimeZones, :valid}
  end

  mishka_gervaz do
    form do
      identity do
        name :store_details
      end

      source do
        actions do
          create :install
          update {:master_update, :update}
          read {:master_get, :read}
        end

        access :create, false
      end

      groups do
        group :details do
          fields [
            :legal_name,
            :address,
            :home_country,
            :phone,
            :weight_unit,
            :time_zone,
            :color,
            :icon
          ]

          ui do
            columns 2
          end
        end
      end

      fields do
        field :legal_name, :text do
          required true
          max_length 80

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Legal name") end
          end
        end

        field :address, :textarea do
          required true
          max_length 200

          ui do
            span 2
            rows 3
            label fn -> dgettext("mishka_gervaz", "Address") end
          end
        end

        field :home_country, :select do
          mode :search
          page_size 20
          options &Countries.choices/0

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Country") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Where the shop is. Pickup and your own delivery are offered to buyers in this country."
              )
            end
          end
        end

        field :phone, :text do
          max_length 24

          ui do
            label fn -> dgettext("mishka_gervaz", "Phone") end
          end
        end

        field :weight_unit, :select do
          required true
          options &MishkaCommerce.Store.StoreProfile.weight_options/0

          ui do
            label fn -> dgettext("mishka_gervaz", "Weights") end
          end
        end

        field :time_zone, :select do
          required true
          mode :search
          page_size 20
          options &TimeZones.options/0

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Time zone") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Reports, \"today\" and the cut-off for same-day sending use this time."
              )
            end
          end
        end

        field :color, Color do
          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Colour of its mark") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "The mark stands beside the name of the store. It is the logo of the site until you pick a colour or an icon."
              )
            end
          end
        end

        field :icon, IconPick do
          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Icon of its mark") end
          end
        end
      end

      submit do
        update do
          label fn -> dgettext("mishka_gervaz", "Save") end
          loading_label fn -> dgettext("mishka_gervaz", "Saving…") end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit TypedPick.Submit
      end

      hooks do
        on_error &MishkaCommerceWeb.FormTemplates.Meanwhile.on_error/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    read :read do
      description "The store's profile."
      primary? true
      pagination keyset?: true, required?: false
    end

    read :current do
      description "The profile of the tenant's store, one row or none."
      get? true
      validate {TenantContext, require_master: false}
    end

    read :public_current do
      description "What anybody may know of the store: its currency, time zone, weights and state."
      get? true
      prepare build(select: @public)
      validate {TenantContext, require_master: false}
    end

    create :install do
      description "Makes the site a store, with the defaults it starts from."
      primary? true
      accept [:order_prefix]
      validate {TenantContext, require_master: false}

      change {Ask,
              question: Events.store_before_create(), payload: &__MODULE__.to_make/2, on: :state}

      change {Tell, notice: Events.store_created(), payload: :store}
    end

    update :update do
      description "Changes the details of the admin's own store."
      primary? true
      require_atomic? false
      accept @details
      validate present(:legal_name), message: @needed
      validate present(:address), message: @needed
      validate {TenantContext, require_master: false}
    end

    update :master_update do
      description "Changes the details of any store, for a master."
      require_atomic? false
      multitenancy :bypass
      accept @details
      validate present(:legal_name), message: @needed
      validate present(:address), message: @needed
      validate {TenantContext, require_master: true}
      change TenantFromSite
    end

    update :renumber do
      description "Gives the next order numbers another prefix. The numbers given stay as they are."
      require_atomic? false
      accept [:order_prefix]
      validate present(:order_prefix), message: @needed
      validate {TenantContext, require_master: false}
      change optimistic_lock(:version)
    end

    update :set_goal do
      description "Says what the store wants to sell in a month."
      require_atomic? false
      accept [:goal]
      validate {OfStore, fields: [:goal]}
      validate {TenantContext, require_master: false}
      change optimistic_lock(:version)
    end

    update :change_currency do
      description "Charges in another currency, while the store holds no amount in the old one."
      require_atomic? false
      accept [:currency]
      validate {TenantContext, require_master: false}
      validate {NoAmounts, []}, where: changing(:currency), before_action?: true
      change set_attribute(:goal, nil), where: changing(:currency)
      change optimistic_lock(:version)
    end

    update :pause do
      description "Stops the sale: the products stay visible and nobody can buy. A plugin may refuse."
      require_atomic? false
      accept [:paused_reason]

      validate attribute_equals(:state, :open),
        message: dgettext_noop("errors", "The store is not open.")

      validate {TenantContext, require_master: false}
      change set_attribute(:state, :paused)
      change {Ask, question: Events.store_before_pause(), payload: :store, on: :state}
      change {Tell, notice: Events.store_paused(), payload: :store}
      change after_transaction(&__MODULE__.sidebar/3)
    end

    update :open do
      description "Opens a store that was paused, or that is set up and has the details its papers need."
      require_atomic? false
      accept []

      validate attribute_in(:state, [:setting_up, :paused]),
        message: dgettext_noop("errors", "The store is open, or closed for good.")

      validate present(:legal_name),
        message: dgettext_noop("errors", "The store needs its legal name first.")

      validate present(:address),
        message: dgettext_noop("errors", "The store needs its address first.")

      validate {TenantContext, require_master: false}
      change set_attribute(:state, :open)
      change set_attribute(:paused_reason, nil)
      change {Tell, notice: Events.store_opened(), payload: :store}
      change after_transaction(&__MODULE__.sidebar/3)
    end

    update :system_next_number do
      description "Takes the next number of an order, or of a test order, whose numbers are their own."
      accept []
      argument :test, :boolean, allow_nil?: false

      change atomic_update(
               :last_order_number,
               expr(if ^arg(:test), do: last_order_number, else: last_order_number + 1)
             )

      change atomic_update(
               :last_test_number,
               expr(if ^arg(:test), do: last_test_number + 1, else: last_test_number)
             )
    end

    update :system_next_credit_note do
      description "Takes the next number of a credit note."
      accept []
      change atomic_update(:last_credit_note_number, expr(last_credit_note_number + 1))
    end

    update :system_set_up do
      description "Gives a store that is being set up its details, the currency too, and opens it."
      require_atomic? false
      accept @facts
      validate attribute_equals(:state, :setting_up)
      validate {OfStore, fields: [:goal]}
      validate present(:legal_name)
      validate present(:address)
      change set_attribute(:state, :open)
    end
  end

  policies do
    policy action(:public_current) do
      authorize_if always()
    end

    policy action([:system_set_up, :system_next_number, :system_next_credit_note]) do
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

    publish_all :create, ["store_profile", [nil, :site_id], "created"]
    publish_all :create, ["area", "store", "created"]

    publish_all :update, ["store_profile", [nil, :site_id], "updated"],
      except: [:system_next_number, :system_next_credit_note]

    publish_all :update, ["area", "store", "changed"],
      except: [:system_next_number, :system_next_credit_note]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :legal_name, :string do
      public? true
      filterable? false
      sortable? false
      constraints max_length: 80
      description "The name the store's papers are in. Nothing until its admin fills it in."
    end

    attribute :address, :string do
      public? true
      filterable? false
      sortable? false
      constraints max_length: 200
      description "The address printed on its papers, as it is written there."
    end

    attribute :phone, :string do
      public? true
      filterable? false
      sortable? false
      constraints max_length: 24
    end

    attribute :currency, :string do
      allow_nil? false
      default "USD"
      public? true
      constraints min_length: 3, max_length: 3
      description "The ISO 4217 code every amount of the store is in."
    end

    attribute :time_zone, :string do
      allow_nil? false
      default "Etc/UTC"
      public? true
      constraints max_length: 64
      description "The IANA time zone its days start and end in."
    end

    attribute :weight_unit, :atom do
      allow_nil? false
      default :metric
      public? true
      constraints one_of: [:metric, :imperial]
      description "Grams and kilograms, or ounces and pounds."
    end

    attribute :home_country, :string do
      public? true
      filterable? false
      sortable? false
      constraints min_length: 2, max_length: 2
      description "The ISO 3166 code of the country it sells from."
    end

    attribute :order_prefix, :string do
      allow_nil? false
      public? true
      filterable? false
      sortable? false
      constraints max_length: 4
      description "What its order numbers start with: `KIL` of `KIL-1001`."
    end

    attribute :last_order_number, :integer do
      allow_nil? false
      default 1000
      public? true
      filterable? false
      sortable? false
    end

    attribute :last_test_number, :integer do
      allow_nil? false
      default 0
      public? true
      filterable? false
      sortable? false
    end

    attribute :last_invoice_number, :integer do
      allow_nil? false
      default 1000
      public? true
      filterable? false
      sortable? false
    end

    attribute :last_credit_note_number, :integer do
      allow_nil? false
      default 1000
      public? true
      filterable? false
      sortable? false
    end

    attribute :state, :atom do
      allow_nil? false
      default :setting_up
      public? true
      constraints one_of: [:setting_up, :open, :paused, :closed]
    end

    attribute :paused_reason, :string do
      public? true
      filterable? false
      sortable? false
      constraints max_length: 200
    end

    attribute :goal, Amount do
      public? true
      filterable? false
      sortable? false
      constraints min: 0, max: Amount.most()
      description "What the store wants to sell in a month."
    end

    attribute :plan, :string do
      public? true
      filterable? false
      sortable? false
    end

    attribute :coming_plan, :string do
      public? true
      filterable? false
      sortable? false
    end

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    has_many :stock_levels, MishkaCommerce.Stock.StockLevel do
      source_attribute :site_id
      destination_attribute :site_id
    end
  end

  calculations do
    calculate :look,
              :struct,
              {OwnLook,
               usual: "store",
               picture: "site.logo",
               offered: ~w(store gift cup leaf book phone laptop spark star brush home cart)} do
      public? true
      filterable? false
      sortable? false
      constraints instance_of: MishkaCommerce.Catalogue.Look

      description "The mark of the store: its site's logo, or its tile once somebody chose a colour or an icon."
    end
  end

  aggregates do
    sum :stock_cost, :stock_levels, :cost do
      authorize? false
      multitenancy :bypass

      description "What the units on its shelves cost, nothing while no cost is known (`MishkaCommerce.Stock.Figures`)."
    end
  end

  identities do
    identity :one_per_site, [:site_id]
  end

  @doc "The choices of the weights field."
  @spec weight_options() :: [{String.t(), String.t()}]
  def weight_options do
    [
      {dgettext("mishka_gervaz", "Grams and kilograms"), "metric"},
      {dgettext("mishka_gervaz", "Ounces and pounds"), "imperial"}
    ]
  end

  @doc "What the plugins are asked before a site becomes a store: there is no profile yet, so what it starts with."
  @spec to_make(Ash.Changeset.t(), term()) :: {:ok, %{store: map()}}
  def to_make(%{tenant: site_id} = changeset, _actor) do
    prefix = Ash.Changeset.get_attribute(changeset, :order_prefix)
    {:ok, %{store: %{site_id: site_id, order_prefix: prefix}}}
  end

  @doc "Has the sidebar of every open page read again whether the store is paused (`MishkaCommerce.Hooks.SidebarStatus`)."
  @spec sidebar(Ash.Changeset.t(), {:ok, struct()} | {:error, term()}, term()) ::
          {:ok, struct()} | {:error, term()}
  def sidebar(_changeset, {:ok, %{site_id: site_id}} = result, _context) do
    SidebarStatus.changed(site_id)
    result
  end

  def sidebar(_changeset, result, _context), do: result
end
