# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Fragments.ProductAdmin do
  @moduledoc """
  The table of the Products page (#29) for `MishkaCommerce.Catalogue.Product`: its columns, tabs, filters and actions,
  drawn as rows or as a gallery.

  The tabs and the tiles above the list come from one count (`MishkaCommerce.Catalogue.counts/1`), and a row from one
  calculation (`MishkaCommerce.Catalogue.Calculations.Listed`), so the page asks the same number of questions for ten
  products and for five thousand. Its tabs and filters are `MishkaCommerce.Catalogue.Fragments.ProductFilters`.

  Its row and bulk actions only tell the page, which asks what has to be asked and runs them as the person
  (`MishkaCommerceWeb.Parts.Catalogue.Moves`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Catalogue.Variant
  alias MishkaCommerce.Stock.StockLevel
  alias MishkaCommerceWeb.Parts.Catalogue.{Moves, ProductRow, ProductTiles}
  alias MishkaCommerceWeb.Templates.{Cards, Columns, Gallery, Rows}

  mishka_gervaz do
    table do
      identity do
        name :commerce_products
        route "/admin/dashboard/commerce/products"
        stream_name :commerce_products
      end

      source do
        actions do
          read {:master_read, :read}
          get {:master_get, :read}
          destroy :destroy
        end

        preload do
          always [:listed, :collections]
          master [:site]
        end
      end

      columns do
        default_sort inserted_at: :desc

        column :name do
          static true
          requires [:listed]
          label fn -> dgettext("mishka_gervaz", "Product") end
          format fn _state, product, _value -> ProductRow.name(product) end

          ui do
            type Columns.Product
            width "minmax(240px,1.9fr)"

            extra %{
              phone: :title,
              sub: {ProductRow, :sub},
              mark: {ProductRow, :mark},
              photo: {ProductRow, :photo}
            }
          end
        end

        column :status do
          label fn -> dgettext("mishka_gervaz", "Status") end

          ui do
            type Columns.StatePill
            width "96px"
            extra %{kind: :product, phone: :pill}
          end
        end

        column :stock do
          static true
          requires [:listed]
          label fn -> dgettext("mishka_gervaz", "Stock") end

          ui do
            type Columns.Stock
            width "minmax(140px,1fr)"
            extra %{of: {ProductRow, :stock}}
          end
        end

        column :price do
          static true
          requires [:listed]
          label fn -> dgettext("mishka_gervaz", "Price") end
          format fn _state, product, _value -> ProductRow.price(product) end

          ui do
            type Columns.Money
            width "minmax(120px,0.9fr)"
          end
        end

        column :collections do
          static true
          requires [:collections]
          label fn -> dgettext("mishka_gervaz", "Collections") end

          ui do
            type Columns.Chips
            width "minmax(130px,1fr)"
            extra %{of: {ProductRow, :collections}}
          end
        end

        column :store do
          static true
          requires [:site_id]
          visible &MishkaGervaz.Table.Templates.Shared.across_tenants?/1
          label fn -> dgettext("mishka_gervaz", "Store") end

          ui do
            type Columns.Store
            width "minmax(110px,0.8fr)"
            extra %{phone: :line}
          end
        end

        column :sold do
          static true
          requires [:listed]
          label fn -> dgettext("mishka_gervaz", "Sent, 30 days") end
          format fn _state, product, _value -> ProductRow.sold(product) end

          ui do
            width "100px"
            align :right
          end
        end
      end

      bulk_actions do
        action :publish do
          handler &Moves.picked_publish/2
          visible fn state -> not Moves.archived?(state) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Set live") end
            icon "eye"
          end
        end

        action :unpublish do
          handler &Moves.picked_unpublish/2
          visible fn state -> not Moves.archived?(state) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Set as draft") end
            icon "edit"
          end
        end

        action :hide do
          handler &Moves.picked_hide/2
          visible fn state -> not Moves.archived?(state) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Hide") end
            icon "lock"
          end
        end

        action :collection do
          handler &Moves.picked_collection/2
          visible fn state -> not Moves.archived?(state) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Add to a collection") end
            icon "layers"
          end
        end

        action :archive do
          handler &Moves.picked_archive/2
          visible fn state -> not Moves.archived?(state) end

          confirm title: &Moves.archive_title/1,
                  body:
                    dgettext_noop(
                      "mishka_gervaz",
                      "They leave the site and the lists. Orders keep their lines, the stock numbers stay, and you can bring them back from the Archived tab."
                    ),
                  tone: :warn,
                  confirm_label: dgettext_noop("mishka_gervaz", "Archive them")

          ui do
            label fn -> dgettext("mishka_gervaz", "Archive") end
            icon "inbox"
            extra %{tone: :danger}
          end
        end

        action :restore do
          handler &Moves.picked_restore/2
          visible &Moves.archived?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Bring back as draft") end
            icon "undo"
          end
        end

        action :export do
          handler &Moves.picked_export/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Export") end
            icon "swap"
          end
        end
      end

      row_actions do
        actions_layout do
          dropdown [:more]
          width "44px"
        end

        dropdown :more do
          ui do
            label fn -> dgettext("mishka_gervaz", "Actions") end
            icon "dots"
          end

          action :edit do
            type :event
            event "product_edit"
            visible fn _product, _state -> Moves.editor?() end

            ui do
              label fn -> dgettext("mishka_gervaz", "Edit") end
              icon "edit"
            end
          end

          action :publish do
            type :event
            event "product_publish"
            visible fn product, _state -> product.status in [:draft, :hidden] end

            render &ProductRow.menu_item/3

            ui do
              label fn -> dgettext("mishka_gervaz", "Set live") end
              icon "eye"
              extra %{note: fn -> dgettext("mishka_gervaz", "Buyers see it and can order it") end}
            end
          end

          action :unpublish do
            type :event
            event "product_unpublish"
            visible fn product, _state -> product.status in [:live, :hidden] end

            render &ProductRow.menu_item/3

            ui do
              label fn -> dgettext("mishka_gervaz", "Set as draft") end
              icon "edit"

              extra %{
                note: fn -> dgettext("mishka_gervaz", "Back to work on it, off the site") end
              }
            end
          end

          action :hide do
            type :event
            event "product_hide"
            visible fn product, _state -> product.status in [:live, :draft] end

            render &ProductRow.menu_item/3

            ui do
              label fn -> dgettext("mishka_gervaz", "Hide from the site") end
              icon "lock"
              extra %{note: fn -> dgettext("mishka_gervaz", "Ready, but not shown") end}
            end
          end

          action :duplicate do
            type :event
            event "product_duplicate"

            ui do
              label fn -> dgettext("mishka_gervaz", "Duplicate") end
              icon "copy"
            end
          end

          action :archive do
            type :event
            event "product_archive"
            visible fn product, _state -> product.status != :archived end

            render &ProductRow.menu_item/3

            ui do
              label fn -> dgettext("mishka_gervaz", "Archive") end
              icon "inbox"

              extra %{
                note: fn -> dgettext("mishka_gervaz", "Put away, off the site and this list") end
              }
            end
          end

          action :restore do
            type :event
            event "product_restore"
            visible fn product, _state -> product.status == :archived end

            ui do
              label fn -> dgettext("mishka_gervaz", "Bring back as draft") end
              icon "undo"
            end
          end
        end
      end

      row do
        selectable true
        path fn product -> "/admin/dashboard/commerce/products/#{product.id}" end
      end

      pagination do
        type :load_more
        page_size 12
      end

      realtime do
        prefix "commerce:product"
        pubsub MishkaCmsCore.PubSub
        also StockLevel, prefix: "commerce:stock_shelf", rows: &__MODULE__.of_level/1
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No product yet"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No product matches"),
                  icon: "tag"

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        mode :bidirectional
        prefix "products"
        params [:filters, :sort, :search, :template]
        preserve_params [:grid]
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Rows
        switchable_templates [Rows, Gallery]

        template_options dense: true,
                         surface: true,
                         testid: "commerce-products",
                         quiet: [:mark],
                         label: fn -> dgettext("mishka_gervaz", "Products") end,
                         empty_text: fn ->
                           dgettext(
                             "mishka_gervaz",
                             "Add your first product with a photo and a price, and it can go live."
                           )
                         end,
                         more: fn -> dgettext("mishka_gervaz", "Show more products") end,
                         min_width: 940,
                         row_label: {ProductRow, :name},
                         above: {ProductTiles, :tiles},
                         foot: {ProductTiles, :foot},
                         card: Cards.ProductCard,
                         card_width: 214,
                         entry: {ProductRow, :card},
                         columns_place: "commerce:products:columns",
                         filters_place: "commerce:products:filters"
      end
    end
  end

  calculations do
    calculate :listed, :map, MishkaCommerce.Catalogue.Calculations.Listed do
      description "What a line of the products list says of it."
    end
  end

  aggregates do
    sum :units_left, :shelf, :to_sell do
      authorize? false
    end
  end

  @doc "The product a level of stock is of, so its row is read again when units move."
  @spec of_level(Ash.Notifier.Notification.t()) :: String.t() | nil
  def of_level(%{data: %{variant_id: id, site_id: site_id}}) do
    Variant
    |> Ash.Query.filter(id == ^id)
    |> Ash.Query.select([:product_id])
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> then(&(&1 && &1.product_id))
  end
end
