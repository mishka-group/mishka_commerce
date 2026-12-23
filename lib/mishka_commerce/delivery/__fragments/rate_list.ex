# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.RateList do
  @moduledoc """
  The rates of one zone on its own page (#43), and the form that makes a rate or changes it (#42). The form asks what the
  picked kind needs, a plugin's kind what its own struct says.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.{Money, PriceSteps, StructFields}
  alias MishkaCommerceWeb.FormTemplates.{Chosen, TypedPick}
  alias MishkaCommerceWeb.Parts.Delivery.{Fields, RateCells}
  alias MishkaCommerceWeb.Templates.{Actions, MiniRows}

  mishka_gervaz do
    table do
      identity do
        name :commerce_shipping_rates
        route "/admin/dashboard/commerce/shipping/zones"
        stream_name :commerce_shipping_rates
      end

      source do
        actions do
          read {:master_list, :list}
          get :read
          destroy :read
        end

        preload do
          always [:zone, :picked, :weight_unit]
        end
      end

      columns do
        default_sort position: :asc

        column :name do
          static true
          requires [:name, :takes, :offered, :picked]
          label fn -> dgettext("mishka_gervaz", "Rate") end
          render &RateCells.name/1

          ui do
            width "minmax(0,1.4fr)"
            extra %{phone: :title}
          end
        end

        column :price do
          static true

          requires [
            :site_id,
            :kind,
            :price_minor,
            :per_kg_minor,
            :free_from_minor,
            :steps,
            :data,
            :currency,
            :weight_unit
          ]

          label fn -> dgettext("mishka_gervaz", "Price") end
          render &RateCells.price/1

          ui do
            width "minmax(0,1.5fr)"
            extra %{phone: :line}
          end
        end

        column :state do
          static true
          requires [:offered, :zone]
          label fn -> dgettext("mishka_gervaz", "State") end
          render &RateCells.state/1

          ui do
            width "140px"
            extra %{phone: :aside}
          end
        end
      end

      row_actions do
        actions_layout do
          inline [:first, :withhold, :offer, :edit, :delete]
          width "150px"
        end

        action :first do
          type :event
          event "rate_first"
          visible fn rate, _state -> rate.offered and not rate.picked end

          ui do
            label fn -> dgettext("mishka_gervaz", "Put it first") end
            icon "chevu"
          end
        end

        action :withhold do
          type :event
          event "rate_withhold"
          visible fn rate, _state -> rate.offered end

          ui do
            label fn -> dgettext("mishka_gervaz", "Stop offering it") end
            icon "pause"
          end
        end

        action :offer do
          type :event
          event "rate_offer"
          visible fn rate, _state -> not rate.offered end

          ui do
            label fn -> dgettext("mishka_gervaz", "Offer it again") end
            icon "play"
          end
        end

        action :edit do
          type Actions.Opens
          event "rate_edit"
          payload fn rate -> %{id: rate.id, window: "commerce-shipping-rate-edit"} end

          ui do
            label fn -> dgettext("mishka_gervaz", "Change this rate") end
            icon "edit"
          end
        end

        action :delete do
          type :event
          event "rate_ask_remove"

          ui do
            label fn -> dgettext("mishka_gervaz", "Delete this rate") end
            icon "trash"
          end
        end
      end

      filters do
        filter :zone_id, :text do
          visible false
          apply &RateCells.by_zone/3
        end
      end

      pagination do
        type :load_more
        page_size 25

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

      empty_state message: dgettext_noop("mishka_gervaz", "No rate yet"), icon: "truck"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MiniRows

        template_options testid: "commerce-shipping-rates",
                         more: &RateCells.more/0,
                         empty_text: &RateCells.empty/0
      end
    end

    form do
      identity do
        name :commerce_shipping_rate
      end

      source do
        actions do
          create {:master_create, :create}
          update :update
          read :read
        end
      end

      groups do
        group :what do
          fields [:name, :zone_id, :takes]

          ui do
            columns 2
            label fn -> dgettext("mishka_gervaz", "What the buyer sees") end
          end
        end

        group :price do
          fields [:kind, :data, :price_minor, :free_from_minor, :per_kg_minor, :steps]

          ui do
            columns 2
            label fn -> dgettext("mishka_gervaz", "What it costs") end
          end
        end
      end

      fields do
        field :name, :text do
          required true
          max_length 40

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Name the buyer sees") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Standard post") end
          end
        end

        field :zone_id, :select do
          show_on :create
          required true
          options &Fields.zones/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Zone") end
          end
        end

        field :takes, :text do
          required true
          max_length 24

          ui do
            label fn -> dgettext("mishka_gervaz", "How long it takes") end
            placeholder fn -> dgettext("mishka_gervaz", "3 to 5 days") end
          end
        end

        field :kind, :select do
          required true
          default "standard"
          options &Fields.kinds/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "How the price is worked out") end
          end
        end

        field :data, StructFields do
          visible &Fields.plugin?/1
          options &Fields.plugin/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Its own settings") end
          end
        end

        field :price_minor, Money do
          default 0
          visible &Fields.built_in?/1
          options &Fields.price/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Price") end
            description fn -> dgettext("mishka_gervaz", "0 makes it free for everyone.") end
          end
        end

        field :free_from_minor, Money do
          default 0
          visible &Fields.built_in?/1
          options &Fields.cart/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Free from a cart of") end
            description fn -> dgettext("mishka_gervaz", "0 means it is never free.") end
          end
        end

        field :per_kg_minor, Money do
          default 0
          visible &Fields.by_weight?/1
          options &Fields.per_kg/1

          ui do
            label fn -> dgettext("mishka_gervaz", "More for each kg (2.2 lb) after the first") end

            description fn ->
              dgettext("mishka_gervaz", "Leave 0 for one price whatever the weight.")
            end
          end
        end

        field :steps, PriceSteps do
          visible &Fields.by_total?/1
          options &Fields.steps/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Another price for a larger cart") end

            description fn ->
              dgettext("mishka_gervaz", "Below the first amount the price above counts.")
            end
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit Chosen.Submit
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
end
