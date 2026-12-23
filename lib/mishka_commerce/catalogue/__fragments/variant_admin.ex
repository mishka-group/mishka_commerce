# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Fragments.VariantAdmin do
  @moduledoc """
  The table of `MishkaCommerce.Catalogue.Variant`, a row for each variant, drawn in two places:

    * the price grid of the page Products (`template: EditGrid`): the prices, the number on the shelf and the status of
      many products typed over in their cells and saved together;
    * "Variants" of the page One product (`fixed_filters: %{product_id: id}`): price, stock and what is on its way, each row
      opening one variant, with the same grid behind "Edit the prices".

  A cell is typed over only where it can be saved (`MishkaCommerceWeb.Parts.Catalogue.VariantCells`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Product, Variant}
  alias MishkaCommerce.Stock.StockLevel
  alias MishkaCommerceWeb.Parts.Catalogue.{VariantCells, VariantRow, VariantView}
  alias MishkaCommerceWeb.Templates.{Columns, EditGrid, Rows}

  @grid &VariantRow.grid?/1
  @list &VariantRow.list?/1

  mishka_gervaz do
    table do
      identity do
        name :commerce_variants
        route "/admin/dashboard/commerce/products"
        stream_name :commerce_variants
      end

      source do
        actions do
          read {:master_read, :read}
          get {:master_get, :read}
          destroy :destroy
        end

        preload do
          always [:listed]
          master [:site]
        end
      end

      columns do
        default_sort product_since: :desc, product_id: :asc, position: :asc

        column :product do
          static true
          requires [:listed]
          visible &VariantRow.grid_of_all?/1
          label fn -> dgettext("mishka_gervaz", "Product") end
          format fn _state, variant, _value -> VariantRow.product(variant) end

          ui do
            type Columns.Product
            width "minmax(180px,1.3fr)"
            extra %{phone: :title, look: {VariantRow, :look}}
          end
        end

        column :shown do
          static true
          requires [:listed, :sku, :active]
          visible @list
          label fn -> dgettext("mishka_gervaz", "Variant") end
          format fn _state, variant, _value -> VariantRow.label(variant) end

          ui do
            type Columns.Product
            width "minmax(160px,1.2fr)"

            extra %{
              phone: :title,
              stays: true,
              tile: 30,
              look: {VariantRow, :tile},
              sub: {VariantRow, :sub},
              mark: {VariantRow, :mark}
            }
          end
        end

        column :sku do
          visible @grid
          label fn -> dgettext("mishka_gervaz", "Variant") end
          format fn _state, variant, _value -> VariantRow.label(variant) end

          ui do
            type Columns.Product
            width "minmax(130px,1.2fr)"

            extra %{
              phone: :title,
              plain: true,
              stays: true,
              sub: {VariantRow, :sub},
              mark: {VariantRow, :mark}
            }
          end
        end

        column :store do
          static true
          requires [:site_id]
          visible &VariantRow.stores?/1
          label fn -> dgettext("mishka_gervaz", "Store") end

          ui do
            type Columns.Store
            width "minmax(100px,0.7fr)"
            extra %{phone: :line}
          end
        end

        column :price do
          static true
          requires [:listed]
          label fn -> dgettext("mishka_gervaz", "Price") end
          format fn _state, variant, _value -> variant.listed.price end

          ui do
            type Columns.Money
            width "112px"
            extra %{edit: {VariantCells, :price}, struck: {VariantRow, :before}}
          end
        end

        column :before do
          static true
          requires [:listed]
          visible @grid
          label fn -> dgettext("mishka_gervaz", "Price before") end
          format fn _state, variant, _value -> variant.listed.before end

          ui do
            type Columns.Money
            width "112px"
            extra %{edit: {VariantCells, :before}}
          end
        end

        column :shelf do
          static true
          requires [:listed]
          visible @grid
          label fn -> dgettext("mishka_gervaz", "On the shelf") end
          format fn _state, variant, _value -> VariantRow.on_shelf(variant) end

          ui do
            width "112px"
            extra %{edit: {VariantCells, :shelf}}
          end
        end

        column :status do
          static true
          requires [:listed]
          visible &VariantRow.grid_of_all?/1
          label fn -> dgettext("mishka_gervaz", "Status") end
          format fn _state, variant, _value -> VariantRow.status(variant) end

          ui do
            width "124px"
            extra %{edit: {VariantCells, :status}}
          end
        end

        column :to_sell do
          static true
          requires [:listed]
          visible @list
          label fn -> dgettext("mishka_gervaz", "To sell") end

          ui do
            type Columns.Stock
            width "124px"
            extra %{of: {VariantRow, :stock}, phone: :aside}
          end
        end

        column :held do
          static true
          requires [:listed]
          visible @list
          label fn -> dgettext("mishka_gervaz", "Held") end
          format fn _state, variant, _value -> VariantRow.held(variant) end

          ui do
            width "40px"
          end
        end

        column :coming do
          static true
          requires [:listed]
          visible @list
          label fn -> dgettext("mishka_gervaz", "Coming") end
          format fn _state, variant, _value -> VariantRow.coming(variant) end

          ui do
            width "58px"
          end
        end

        column :sold do
          static true
          requires [:listed]
          visible @list
          label fn -> dgettext("mishka_gervaz", "Sent, 30 d") end
          format fn _state, variant, _value -> VariantRow.sold(variant) end

          ui do
            width "66px"
          end
        end
      end

      filters do
        filter :product_id, :text do
          visible false
          apply fn query, id, _state -> Ash.Query.filter(query, product_id == ^id) end
        end
      end

      row_actions do
        actions_layout do
          inline [:open]
          width "44px"
        end

        action :open do
          type :drawer
          open &VariantView.view/2
          visible fn _variant, state -> VariantRow.list?(state) end

          drawer title: &VariantRow.label/1,
                 sub: fn variant -> variant.sku end,
                 icon: "layers"

          ui do
            label fn -> dgettext("mishka_gervaz", "Open") end
            icon "eye"

            class "mk-b2 inline-flex size-9 cursor-pointer items-center justify-center rounded-[10px] border border-[#ecebe6] bg-white text-[#5c5a54] max-[640px]:min-w-11 [&_.lbl]:sr-only"
          end
        end

        action :edit_cells do
          type :event
          event "edit_cells"
        end
      end

      pagination do
        type :load_more
        page_size 24
      end

      realtime do
        pubsub MishkaCmsCore.PubSub
        also StockLevel, prefix: "commerce:stock_shelf", rows: & &1.data.variant_id
        also Product, prefix: "commerce:product", rows: &__MODULE__.of_product/1
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No variant yet"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No product matches"),
                  icon: "layers"

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        mode :bidirectional
        prefix "products"
        params [:filters, :sort, :search]
        preserve_params [:grid]
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Rows
        switchable_templates [Rows, EditGrid]
        keep_loaded_records true

        template_options dense: true,
                         testid: "commerce-variants",
                         quiet: [:mark],
                         label: fn -> dgettext("mishka_gervaz", "Variants") end,
                         more: fn -> dgettext("mishka_gervaz", "Show more variants") end,
                         min_width: 600,
                         surface: {VariantRow, :alone?},
                         row_label: {VariantRow, :label},
                         columns_place: {VariantRow, :columns_place},
                         filters_place: {VariantRow, :filters_place},
                         edit_template: :commerce_edit_grid,
                         close: {VariantRow, :close},
                         check: {VariantCells, :check},
                         save: {VariantCells, :save}
      end
    end
  end

  calculations do
    calculate :listed, :map, MishkaCommerce.Catalogue.Calculations.VariantListed do
      description "What a line of a list of variants says of it."
    end

    calculate :product_since, :utc_datetime_usec, expr(product.inserted_at)
  end

  @doc "The variants of a product that changed, so their rows are read again."
  @spec of_product(Ash.Notifier.Notification.t()) :: [String.t()]
  def of_product(%{data: %{id: id, site_id: site_id}}) do
    Variant
    |> Ash.Query.filter(product_id == ^id)
    |> Ash.Query.select([:id])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(& &1.id)
  end
end
