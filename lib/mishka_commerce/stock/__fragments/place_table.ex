# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Fragments.PlaceTable do
  @moduledoc "The places of a store on the Stock page (#34), and the form that adds or renames one."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.StoreField
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Stock.PlaceCard

  mishka_gervaz do
    table do
      identity do
        name :commerce_places
        route "/admin/dashboard/commerce/stock"
        stream_name :commerce_places
      end

      source do
        actions do
          read {:master_places, :places}
          get {:master_places, :places}
          destroy :read
        end

        preload do
          always [:units, :variant_count]
          master [:site]
        end
      end

      row do
        event "stock_place"
        payload fn record -> %{id: record.id} end
      end

      columns do
        default_sort site_id: :asc, id: :asc

        column :name do
          label fn -> dgettext("mishka_gervaz", "Name") end
        end
      end

      pagination do
        type :load_more
        page_size 12
        max_page_size 60
      end

      empty_state message: dgettext_noop("mishka_gervaz", "The Shop is made with the first unit")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Gallery

        template_options testid: "commerce-places",
                         card: PlaceCard,
                         entry: {PlaceCard, :entry},
                         card_width: 150,
                         gap: 8,
                         plain: true,
                         more: &PlaceCard.more/0
      end
    end

    form do
      identity do
        name :commerce_place
      end

      source do
        actions do
          create {:master_create, :create}
          update {:master_update, :update}
          read {:master_places, :places}
        end
      end

      fields do
        field :site_id, :relation do
          resource MishkaCmsCore.Runtime.Site
          restricted true
          show_on :create
          required true
          display_field :name
          search_field :name
          mode :search
          readonly &StoreField.handed?/1
          load &StoreField.stores/2

          ui do
            span 2
            label &StoreField.label/0
          end
        end

        field :name, :text do
          required true
          max_length 30

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Name") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Storeroom") end
          end
        end

        field :note, :text do
          max_length 60

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "What it is") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Optional, such as: the room behind the counter")
            end
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit TypedPick.Submit
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
