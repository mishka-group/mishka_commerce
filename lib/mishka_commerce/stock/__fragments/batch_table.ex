# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Fragments.BatchTable do
  @moduledoc "The batches on their way as cards on the Stock page (#34), and the form that expects one."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.StoreField
  alias MishkaCommerceWeb.FieldTypes.{UnitsEach, Whole}
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Stock.{BatchCard, Change}

  mishka_gervaz do
    table do
      identity do
        name :commerce_batches
        route "/admin/dashboard/commerce/stock"
        stream_name :commerce_batches
      end

      source do
        actions do
          read {:master_on_the_way, :on_the_way}
          get {:master_on_the_way, :on_the_way}
          destroy :read
        end

        preload do
          always [
            :units,
            :due_in,
            :line_count,
            :brings_back,
            :waiting
          ]

          master [:site]
        end
      end

      columns do
        default_sort expected_on: :asc, id: :asc

        column :name do
          label fn -> dgettext("mishka_gervaz", "What it is") end
        end
      end

      row_actions do
        action :receive do
          type :event
          event "batch_receive"
          visible &BatchCard.keeps?/2
          payload fn record -> %{id: record.id} end

          confirm title: &BatchCard.receive_title/1,
                  body: &BatchCard.receive_body/1,
                  confirm_label: fn _row -> dgettext("mishka_gervaz", "Receive") end

          ui do
            label fn -> dgettext("mishka_gervaz", "Receive") end
            icon "check"
          end
        end

        action :cancel do
          type :event
          event "batch_cancel"
          visible &BatchCard.keeps?/2
          payload fn record -> %{id: record.id} end

          confirm title: &BatchCard.cancel_title/1,
                  body: &BatchCard.cancel_body/1,
                  tone: :danger,
                  confirm_label: fn _row -> dgettext("mishka_gervaz", "It does not come") end

          ui do
            label fn -> dgettext("mishka_gervaz", "It does not come") end
            icon "x"

            class "mk-b2 inline-flex size-9 cursor-pointer items-center justify-center rounded-[10px] border border-[#ecebe6] bg-white text-[#5c5a54] max-[640px]:min-w-11 [&_.lbl]:sr-only"
          end
        end
      end

      pagination do
        type :load_more
        page_size 6
        max_page_size 60
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No batch is expected")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Gallery

        template_options testid: "commerce-batches",
                         card: BatchCard,
                         entry: {BatchCard, :entry},
                         card_width: 300,
                         gap: 12,
                         plain: true,
                         more: &BatchCard.more/0,
                         empty_text: &BatchCard.empty_text/0
      end
    end

    form do
      identity do
        name :commerce_batch
      end

      source do
        actions do
          create {:master_create, :create}
          update :create
          read :read
        end

        access :update, false
      end

      groups do
        group :batch do
          fields [:site_id, :name, :arrives_in, :variant_ids, :units_of, :supplier, :location_id]

          ui do
            columns 2
          end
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
          max_length 40

          ui do
            label fn -> dgettext("mishka_gervaz", "What it is") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Kiln firing 49") end
          end
        end

        field :arrives_in, Whole do
          virtual true
          required true
          default 7
          min 0
          max 365

          ui do
            label fn -> dgettext("mishka_gervaz", "Arrives in, days") end
          end
        end

        field :variant_ids, :relation do
          virtual true
          required true
          resource MishkaCommerce.Stock.Shelf
          mode :search_multi
          page_size 20
          load_action {:master_list, :list}
          load &Change.variants/2
          search_field :known_as
          display_field &Change.variant_label/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Variants in it") end
            placeholder fn -> dgettext("mishka_gervaz", "Part of a name, an option or a SKU") end
            empty_text fn -> dgettext("mishka_gervaz", "No variant fits") end
          end
        end

        field :units_of, UnitsEach do
          virtual true
          options &Change.picked_variants/1
          visible &Change.picked_any?/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Units of each") end
          end
        end

        field :supplier, :text do
          max_length 80

          ui do
            label fn -> dgettext("mishka_gervaz", "Where it comes from") end
            placeholder fn -> dgettext("mishka_gervaz", "Optional, such as our studio") end
          end
        end

        field :location_id, :select do
          visible &Change.places?/1
          options &Change.places/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Which place it goes to") end
            placeholder fn -> dgettext("mishka_gervaz", "The Shop") end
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
