# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Fragments.ShelfTable do
  @moduledoc """
  The list of the Stock page (#34), its count, and the form that changes the units of one variant.

  "Count the shelf" is the list in `MishkaCommerceWeb.Templates.EditGrid`: a number typed next to each variant,
  saved together by `MishkaCommerce.Stock.count/2`. The page draws it as a table of its own, whose fixed filter `place` is
  the place that is counted. The row's first order is what needs somebody first.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.Whole
  alias MishkaCommerceWeb.Parts.Stock.{Change, List}
  alias MishkaCommerceWeb.Templates.Columns

  mishka_gervaz do
    table do
      identity do
        name :commerce_stock
        route "/admin/dashboard/commerce/stock"
        stream_name :commerce_stock
      end

      source do
        actions do
          read {:master_list, :list}
          get {:master_list, :list}
          destroy :read
        end

        preload do
          always [
            :name,
            :to_sell,
            :state,
            :held,
            :on_shelf,
            :coming,
            :waiting,
            :lasts,
            :is_set,
            :live,
            :draft,
            :all_gone,
            :pre_ordered,
            :by_place,
            :look
          ]

          master [:site]
        end
      end

      row do
        event "stock_open"
        payload fn record -> %{id: record.id} end
      end

      columns do
        default_sort need: :asc, to_sell: :asc, id: :asc

        column :variant do
          static true

          requires [
            :id,
            :name,
            :option_values,
            :sku,
            :draft,
            :all_gone,
            :is_set,
            :waiting,
            :look,
            :site_id
          ]

          label fn -> dgettext("mishka_gervaz", "Variant") end
          render &List.variant/1

          ui do
            width "minmax(230px,1.9fr)"
            extra %{phone: :title}
          end
        end

        column :store do
          static true
          requires [:site_id]
          visible &MishkaGervaz.Table.Templates.Shared.across_tenants?/1
          label fn -> dgettext("mishka_gervaz", "Store") end

          ui do
            type Columns.Store
            width "104px"
            extra %{phone: :line}
          end
        end

        column :to_sell do
          static true
          requires [:to_sell, :state, :live]
          label fn -> dgettext("mishka_gervaz", "To sell") end
          render &List.to_sell/1

          ui do
            width "150px"
            extra %{phone: :pill, edit: {List, :count_cell}}
          end
        end

        column :held do
          static true
          requires [:held, :is_set, :by_place]
          label fn -> dgettext("mishka_gervaz", "Held by orders") end
          render &List.held/2

          ui do
            width "96px"
            align :right
          end
        end

        column :on_shelf do
          static true
          requires [:on_shelf, :is_set, :by_place]
          label fn -> dgettext("mishka_gervaz", "On the shelf") end
          render &List.on_shelf/2

          ui do
            width "88px"
            align :right
          end
        end

        column :coming do
          static true
          requires [:coming]
          label fn -> dgettext("mishka_gervaz", "On its way") end
          render &List.coming/1

          ui do
            width "78px"
            align :right
          end
        end

        column :low_from do
          static true
          requires [:id, :low_from, :site_id]
          label fn -> dgettext("mishka_gervaz", "Low from") end
          render &List.low_from/2

          ui do
            width "70px"
            align :right
          end
        end

        column :lasts do
          static true
          requires [:lasts, :state, :coming]
          label fn -> dgettext("mishka_gervaz", "Lasts about") end
          render &List.lasts/1

          ui do
            width "112px"
          end
        end
      end

      filters do
        filter :tab, :tabs do
          options &List.tabs/0
          apply &List.by_tab/3

          ui do
            label fn -> dgettext("mishka_gervaz", "Which variants") end
          end
        end

        filter :mark, :select do
          options &List.marks/0
          apply &List.by_mark/3
        end

        filter :q, :text do
          apply &List.search/3

          ui do
            label fn -> dgettext("mishka_gervaz", "Search") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Search a product, option or SKU…")
            end
          end
        end

        filter :place, :text do
          visible false
          apply &List.by_place/3
        end

        filter :order, :select do
          options &List.order_options/0
          apply &List.ordered/3

          ui do
            label fn -> dgettext("mishka_gervaz", "In order of") end
            prompt dgettext_noop("mishka_gervaz", "What needs you first")
          end
        end
      end

      row_actions do
        actions_layout do
          width "34px"
        end

        action :change do
          type :event
          event "stock_change"
          visible &List.changes?/2
          payload fn record -> %{id: record.id} end

          ui do
            label fn -> dgettext("mishka_gervaz", "Change the stock") end
            icon "sliders"

            class "mk-b2 inline-flex size-[30px] cursor-pointer items-center justify-center gap-[7px] rounded-lg border border-[#ecebe6] bg-white text-xs font-bold text-[#5c5a54] min-[981px]:[&_.lbl]:sr-only max-[980px]:h-9 max-[980px]:w-auto max-[980px]:px-[13px]"
          end
        end

        action :edit_cells do
          type :event
          event "edit_cells"
          visible &List.changes?/2
          payload fn record -> %{id: record.id} end
        end
      end

      pagination do
        type :load_more
        page_size 12
        max_page_size 200

        ui do
          show_total true
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "Nothing to count yet"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No variant matches")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled true
        mode :bidirectional
        prefix "stock"
        params [:filters, :search]
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Rows

        switchable_templates [
          MishkaCommerceWeb.Templates.Rows,
          MishkaCommerceWeb.Templates.EditGrid
        ]

        keep_loaded_records true

        template_options dense: true,
                         min_width: 1020,
                         testid: "commerce-stock",
                         quiet: [:mark],
                         filters_place: MishkaCommerce.Events.stock_filters(),
                         edit_template: :commerce_edit_grid,
                         edit_button: false,
                         grid_title: {List, :count_title},
                         changes_label: &List.count_changed/1,
                         close: {List, :count_over},
                         close_label: &List.count_cancel/0,
                         save_label: &List.count_save/0,
                         check: {List, :check_count},
                         save: {List, :save_count},
                         more: &List.more/0,
                         nothing: {List, :nothing},
                         empty_text: &List.empty_text/0
      end
    end

    form do
      identity do
        name :commerce_stock_change
      end

      source do
        actions do
          create :change_stock
          update {:master_change_stock, :change_stock}
          read {:master_list, :list}
        end

        preload do
          always [:name, :to_sell, :held, :on_shelf, :levels]
        end

        access :create, false
      end

      layout do
        notice :after do
          position :before_submit
          type :neutral

          ui do
            class "mt-4!"
          end

          visible &Change.after?/1
          content &Change.after_words/1
        end
      end

      groups do
        group :change do
          fields [:way, :units, :kind, :location_id, :note]

          ui do
            columns 2
          end
        end
      end

      fields do
        field :way, :choice_cards do
          virtual true
          default :add
          options &Change.ways/0

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "What happened") end
          end
        end

        field :units, Whole do
          virtual true
          required true
          min 0
          max 99_999

          ui do
            label fn -> dgettext("mishka_gervaz", "Units") end
            description &Change.units_help/1
          end
        end

        field :kind, :select do
          virtual true
          default :counted
          options &Change.reasons/0

          ui do
            label fn -> dgettext("mishka_gervaz", "Reason") end
          end
        end

        field :location_id, :select do
          virtual true
          visible &Change.places?/1
          options &Change.places_of/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Which place") end

            placeholder fn ->
              dgettext("mishka_gervaz", "The Shop, or all of them for a count")
            end
          end
        end

        field :note, :text do
          virtual true
          max_length 120

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Note for the log") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Optional, such as the batch or who counted")
            end
          end
        end
      end

      hooks do
        before_save &Change.seen/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
