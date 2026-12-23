# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.BoxList do
  @moduledoc "The boxes of a store on the Shipping page (#42), and the form of one."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.{Color, IconPick, Measure}
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Delivery.{BoxCard, Fields}
  alias MishkaCommerceWeb.Templates.Actions

  mishka_gervaz do
    table do
      identity do
        name :commerce_boxes
        route "/admin/dashboard/commerce/shipping"
        stream_name :commerce_boxes
      end

      source do
        actions do
          read {:master_list, :list}
          get :read
          destroy :read
        end

        preload do
          always [:look, :weight_unit]
        end
      end

      columns do
        default_sort id: :asc

        column :name do
          label fn -> dgettext("mishka_gervaz", "Box") end
        end
      end

      row_actions do
        actions_layout do
          inline [:usual]
          dropdown [:more]
        end

        action :usual do
          type :event
          event "box_usual"
          visible fn box, _state -> not box.usual end

          ui do
            label fn -> dgettext("mishka_gervaz", "Make usual") end
            icon "check"
          end
        end

        dropdown :more do
          ui do
            label fn -> dgettext("mishka_gervaz", "Actions") end
            icon "dots"
          end

          action :edit do
            type Actions.Opens
            event "box_edit"
            payload fn box -> %{id: box.id, window: "commerce-shipping-box-edit"} end

            ui do
              label fn -> dgettext("mishka_gervaz", "Change this box") end
              icon "edit"
            end
          end

          action :delete do
            type :event
            event "box_remove"

            ui do
              label fn -> dgettext("mishka_gervaz", "Delete this box") end
              icon "trash"
            end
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

      empty_state message: dgettext_noop("mishka_gervaz", "No box yet"), icon: "box"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Gallery

        template_options testid: "commerce-shipping-boxes",
                         card: BoxCard,
                         entry: {BoxCard, :entry},
                         columns: 1,
                         gap: 0,
                         plain: true,
                         more: &BoxCard.more/0,
                         empty_text: &BoxCard.empty/0
      end
    end

    form do
      identity do
        name :commerce_box
      end

      source do
        actions do
          create {:master_create, :create}
          update :update
          read :read
        end
      end

      fields do
        field :name, :text do
          required true
          max_length 30

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Name") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Tube for posters") end
          end
        end

        field :size, :text do
          required true
          max_length 24

          ui do
            label fn -> dgettext("mishka_gervaz", "Inside size") end
            placeholder "30 × 10 × 10 cm"
          end
        end

        field :weight_grams, Measure do
          required true
          options &Fields.weight/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Weight when empty") end
          end
        end

        field :color, Color do
          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Colour") end
          end
        end

        field :icon, IconPick do
          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Icon") end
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
