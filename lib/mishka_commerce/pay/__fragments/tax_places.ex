# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Fragments.TaxPlaces do
  @moduledoc """
  "Where the store collects tax" of the Tax page: its table, "Collect in a new place" and the tax number of a place
  (`MishkaCommerce.Pay.TaxRegistration`). A place the tax service was not heard from about is in the list too, with what
  is in the way, and can be asked again, stopped or taken off the list.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Pay.TaxTry
  alias MishkaCommerceWeb.FormTemplates.{Chosen, TypedPick}
  alias MishkaCommerceWeb.Parts.Pay.TaxPlace
  alias MishkaCommerceWeb.Templates.{Actions, MiniRows}

  mishka_gervaz do
    table do
      identity do
        name :tax_places
        route "/admin/dashboard/commerce/tax"
        stream_name :tax_places
      end

      source do
        actions do
          read :of_mode
          get :read
          destroy :read
        end
      end

      columns do
        default_sort country: :asc

        column :country do
          static true
          requires [:country, :region]
          label fn -> dgettext("mishka_gervaz", "Place") end
          render &TaxPlace.place/1

          ui do
            width "minmax(0,2fr)"
            extra %{phone: :title}
          end
        end

        column :tax_number do
          label fn -> dgettext("mishka_gervaz", "Number") end
          render &TaxPlace.number/1

          ui do
            width "minmax(0,1fr)"
          end
        end

        column :state do
          static true
          requires [:state, :started_at, :trouble]
          label fn -> dgettext("mishka_gervaz", "State") end
          render &TaxPlace.state/1

          ui do
            width "140px"
            extra %{phone: :line}
          end
        end
      end

      row_actions do
        actions_layout do
          inline [:try, :again]
          dropdown [:more]
          width "160px"
        end

        action :try do
          type :event
          event "tax_try"
          visible fn place, _state -> TaxTry.possible?(place) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Try a cart") end
            icon "cart"
          end
        end

        action :again do
          type :event
          event "tax_again"
          visible fn place, _state -> place.trouble != nil end

          ui do
            label fn -> dgettext("mishka_gervaz", "Try again") end
            icon "refresh"
          end
        end

        dropdown :more do
          ui do
            label fn -> dgettext("mishka_gervaz", "Actions") end
            icon "dots"
          end

          action :number do
            type Actions.Opens
            event "tax_number"
            visible fn place, _state -> place.state == :collecting end
            payload fn place -> %{id: place.id, window: "commerce-tax-number"} end

            ui do
              label fn -> dgettext("mishka_gervaz", "Tax number") end
              icon "edit"
            end
          end

          action :stop do
            type :event
            event "tax_stop"
            visible fn place, _state -> place.state in [:starting, :collecting] end

            ui do
              label fn -> dgettext("mishka_gervaz", "Stop") end
              icon "x"
            end
          end

          action :forget do
            type :event
            event "tax_forget"
            visible fn place, _state -> place.state == :stopping and place.trouble != nil end

            ui do
              label fn -> dgettext("mishka_gervaz", "Take it off the list") end
              icon "x"
            end
          end
        end
      end

      filters do
        filter :key_set, :text do
          visible false
          apply fn query, value, _state -> Ash.Query.set_argument(query, :key_set, value) end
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

      empty_state message:
                    dgettext_noop("mishka_gervaz", "No tax is added to any order right now"),
                  icon: "check"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MiniRows
        template_options empty_text: &TaxPlace.empty/0
      end
    end

    form do
      identity do
        name :tax_place
      end

      source do
        actions do
          create :collect
          update :write_number
          read :read
        end
      end

      fields do
        field :country, :select do
          required true
          show_on :create
          mode :search
          page_size 20
          options &TaxPlace.countries/0

          ui do
            label fn -> dgettext("mishka_gervaz", "Country") end
          end
        end

        field :region, :text do
          show_on :create
          max_length 3
          visible &TaxPlace.region?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "State or province") end
            placeholder fn -> dgettext("mishka_gervaz", "Its short code, such as CA") end
          end
        end

        field :tax_number, :text do
          max_length 30

          ui do
            label fn -> dgettext("mishka_gervaz", "Tax number, if you have it") end
            placeholder fn -> dgettext("mishka_gervaz", "Can be added later") end
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit Chosen.Submit
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
