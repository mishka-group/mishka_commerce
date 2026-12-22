# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.PickupList do
  @moduledoc "The pickup places of a store on the Shipping page (#42), and the form of one."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Delivery.{Fields, PlaceCard}
  alias MishkaCommerceWeb.Templates.Actions

  mishka_gervaz do
    table do
      identity do
        name :commerce_pickup_points
        route "/admin/dashboard/commerce/shipping"
        stream_name :commerce_pickup_points
      end

      source do
        actions do
          read {:master_list, :list}
          get :read
          destroy :read
        end
      end

      columns do
        default_sort id: :asc

        column :name do
          label fn -> dgettext("mishka_gervaz", "Place") end
        end
      end

      row_actions do
        action :edit do
          type Actions.Opens
          event "place_edit"
          payload fn place -> %{id: place.id, window: "commerce-shipping-place-edit"} end

          ui do
            label fn -> dgettext("mishka_gervaz", "Change this place") end
            icon "edit"
          end
        end

        action :delete do
          type :event
          event "place_ask_remove"

          ui do
            label fn -> dgettext("mishka_gervaz", "Remove this place") end
            icon "trash"
          end
        end
      end

      pagination do
        type :load_more
        page_size 10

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

      empty_state message: dgettext_noop("mishka_gervaz", "No pickup place yet"), icon: "store"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Gallery

        template_options testid: "commerce-shipping-places",
                         card: PlaceCard,
                         entry: {PlaceCard, :entry},
                         columns: 1,
                         gap: 8,
                         plain: true,
                         more: &PlaceCard.more/0,
                         empty_text: &PlaceCard.empty/0
      end
    end

    form do
      identity do
        name :commerce_pickup_point
      end

      source do
        actions do
          create {:master_create, :create}
          update :update
          read :read
        end
      end

      layout do
        notice :free do
          position :before_submit
          type :info

          content fn _state ->
            dgettext(
              "mishka_gervaz",
              "Pickup is always free. The buyer picks the place at the delivery step."
            )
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
            placeholder fn -> dgettext("mishka_gervaz", "Such as The studio") end
          end
        end

        field :address, :textarea do
          required true
          max_length 160

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Address") end
            rows 2
          end
        end

        field :hours, :text do
          required true
          max_length 60

          ui do
            label fn -> dgettext("mishka_gervaz", "Open") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Monday to Saturday, 10:00 to 18:00")
            end
          end
        end

        field :ready_in, :select do
          required true
          default :two_hours
          options &Fields.ready/0

          ui do
            label fn -> dgettext("mishka_gervaz", "Ready after the payment") end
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
end
