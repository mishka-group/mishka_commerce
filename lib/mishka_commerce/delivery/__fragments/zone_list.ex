# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.ZoneList do
  @moduledoc """
  The zones of a store on the Shipping page (#42), each with its rates under it
  (`MishkaCommerceWeb.Templates.Cards.ZoneCard`), and the form that makes one or gives it another name.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.{Color, Countries, IconPick}
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Delivery.{Fields, Words, ZoneEntry}
  alias MishkaCommerceWeb.Templates.Cards.ZoneCard

  mishka_gervaz do
    table do
      identity do
        name :commerce_shipping_zones
        route "/admin/dashboard/commerce/shipping"
        stream_name :commerce_shipping_zones
      end

      source do
        actions do
          read {:master_list, :list}
          get :read
          destroy :read
        end

        preload do
          always [:look, :countries, :offered_count, :rates, :weight_unit]
        end
      end

      row do
        path &Words.path/1
      end

      columns do
        default_sort id: :asc

        column :name do
          label fn -> dgettext("mishka_gervaz", "Zone") end
        end
      end

      pagination do
        type :load_more
        page_size 20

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

      empty_state message: dgettext_noop("mishka_gervaz", "No zone yet"), icon: "globe"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Gallery

        template_options testid: "commerce-shipping-zones",
                         card: ZoneCard,
                         entry: {ZoneEntry, :entry},
                         columns: 1,
                         gap: 12,
                         plain: true,
                         more: &ZoneEntry.more/0,
                         empty_text: &ZoneEntry.empty/0
      end
    end

    form do
      identity do
        name :commerce_shipping_zone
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
          max_length 40

          ui do
            label fn -> dgettext("mishka_gervaz", "Name, for your team") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Europe") end
          end
        end

        field :countries, Countries do
          virtual true
          show_on :create
          required true
          options &Fields.countries/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Countries") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Only countries that are in no zone yet. Move a country on the page of its zone."
              )
            end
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
