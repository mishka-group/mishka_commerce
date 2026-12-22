# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.ShownCurrency do
  @moduledoc """
  A currency a visitor may read the prices of a store in, beside its own. The order is still charged in the
  store's (`MishkaCommerce.Store.StoreProfile`).

  `rate` is what one unit of the store's currency is in this one, as a person typed it, with `rate_from`, the
  currency it was typed for, and `rate_at`, when. A plugin may know a newer one. Read a price through
  `MishkaCommerce.Store.Helpers.Rates`, which says which rate is used and rounds: never from a row of this.

  A currency with no rate, or one typed for a currency the store no longer charges in, stays in the list and is
  not shown to visitors.

  Everybody may read the list with its rates (`:public_list`), since the shop's pages are drawn from it. A
  change needs `admin:dashboard:commerce:storefront`, and is told on the `store` topic.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events, MishkaGervaz.Resource],
    fragments: [
      MishkaCommerce.Resources.Fragments.StorefrontPolicies,
      MishkaCommerce.Resources.Fragments.EditedByPeople
    ]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Store.Changes.StampRate
  alias MishkaCommerce.Store.Validations.SensibleRate
  alias MishkaCommerceWeb.FieldTypes.Rate
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Store.CurrencyCard
  alias MishkaCommerceWeb.Templates.{Actions, Gallery}

  @needed dgettext_noop("errors", "is required")

  postgres do
    table "mishka_commerce_shown_currencies"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:create, :update, :switch, :destroy]
  end

  mishka_gervaz do
    table do
      identity do
        name :shown_currencies
        route "/admin/dashboard/commerce/languages"
        stream_name :shown_currencies
      end

      source do
        read_in_process true

        actions do
          read :admin_list
          get :read
          destroy :destroy
        end
      end

      columns do
        default_sort code: :asc

        column :code do
          label fn -> dgettext("mishka_gervaz", "Currency") end
        end
      end

      row_actions do
        action :rate do
          type Actions.Opens
          event "currency_rate"
          payload fn currency -> %{id: currency.id, window: "commerce-languages-rate"} end

          ui do
            label fn -> dgettext("mishka_gervaz", "Set the rate") end
            icon "edit"
          end
        end

        action :remove do
          type :event
          event "currency_remove"

          ui do
            label fn -> dgettext("mishka_gervaz", "Remove") end
            icon "trash"
          end
        end

        action :switch do
          type Actions.Switch
          event "currency_switch"
          payload &CurrencyCard.switch/1
        end
      end

      pagination do
        type :load_more
        page_size 50

        ui do
          show_total false
        end
      end

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      empty_state message: dgettext_noop("mishka_gervaz", "Prices are shown in one currency"),
                  icon: "coin"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Gallery

        template_options card: CurrencyCard,
                         entry: {CurrencyCard, :entry},
                         columns: 1,
                         plain: true,
                         gap: 8,
                         row_label: :code,
                         empty_text: &CurrencyCard.empty/0
      end
    end

    form do
      identity do
        name :shown_currency
      end

      source do
        actions do
          create :create
          update :update
          read {:master_get, :read}
        end
      end

      fields do
        field :code, :select do
          required true
          mode :search
          page_size 20
          show_on :create
          options fn state -> state.defaults[:currencies] || [] end

          ui do
            label fn -> dgettext("mishka_gervaz", "Currency") end
          end
        end

        field :rate, Rate do
          required true
          options &Rate.options/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Rate") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Visitors read prices at this rate until somebody types another."
              )
            end
          end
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
      description "The currencies of the store, on and off."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :admin_list do
      description "The currencies of the store with what each shows now (`MishkaCommerce.Store.Preparations.WithRates`)."
      pagination offset?: true, required?: false, countable: false, default_limit: 50
      prepare MishkaCommerce.Store.Preparations.WithRates
    end

    read :public_list do
      description "The currencies of the store, with the rates typed for them, for the shop's pages."
      prepare build(sort: [code: :asc])
      validate {TenantContext, require_master: false}
    end

    create :create do
      description "Shows the store's prices in one more currency, at a typed rate."
      primary? true
      accept [:code, :rate]
      validate present(:rate), message: @needed
      validate {TenantContext, require_master: false}
      validate SensibleRate
      change StampRate
    end

    update :update do
      description "Types a new rate."
      primary? true
      require_atomic? false
      accept [:rate]
      validate present(:rate), message: @needed
      validate {TenantContext, require_master: false}
      validate SensibleRate
      change StampRate
    end

    update :switch do
      description "Shows the prices in it, or no longer does. Its rate is kept."
      require_atomic? false
      accept [:on]
      validate {TenantContext, require_master: false}
    end

    destroy :destroy do
      description "Takes it off the list, with its rate."
      primary? true
      require_atomic? false
      validate {TenantContext, require_master: false}
    end
  end

  policies do
    policy action(:public_list) do
      authorize_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "store", "changed"]
    publish_all :update, ["area", "store", "changed"]
    publish_all :destroy, ["area", "store", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :code, :string do
      allow_nil? false
      public? true
      constraints min_length: 3, max_length: 3, match: ~r/\A[A-Z]{3}\z/
      description "The ISO 4217 code of the currency."
    end

    attribute :rate, :decimal do
      public? true
      constraints precision: 20, scale: 8
      description "What one unit of the store's currency is in this one, as somebody typed it."
    end

    attribute :rate_from, :string do
      public? true
      constraints max_length: 3
      description "The currency the store charged in when the rate was typed."
    end

    attribute :rate_at, :utc_datetime do
      public? true
      description "When the rate was typed."
    end

    attribute :on, :boolean do
      allow_nil? false
      default true
      public? true
      description "Whether visitors may see prices in it."
    end

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  identities do
    identity :one_of_a_code, [:site_id, :code] do
      message "is shown already"
    end
  end
end
