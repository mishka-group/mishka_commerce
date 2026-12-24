# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Fragments.ProductForm do
  @moduledoc """
  The form of the product editor (#31) for `MishkaCommerce.Catalogue.Product`, one form and one save for the whole product
  (ADR 0019). Its page, `MishkaCommerceWeb.Live.Admin.Dashboard.ProductEdit.Index`, places the groups in cards.

  The parts of the product, `:draft`, `:listing`, `:variants_grid`, `:photos_box`, `:parts_box` and `:related_box`, are six
  looks at one param, `"draft"` (`MishkaCommerceWeb.Parts.Catalogue.Editor.Draft`), and become the action's `content` on a
  save. The page hands what it knows of the store in the default `about:`
  (`MishkaCommerceWeb.Parts.Catalogue.Editor.Held`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.{Color, CustomFields, IconPick, KindFields, ProductDraft}

  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{
    Draft,
    Events,
    Held,
    Picks,
    Submit,
    Validation,
    Words
  }

  mishka_gervaz do
    form do
      identity do
        name :commerce_product
      end

      source do
        actions do
          create :create
          update :update
          read :whole
        end
      end

      events Events do
        relation Picks
        validation Validation
        submit Submit
      end

      groups do
        group :words do
          fields [:draft]
        end

        group :variants do
          fields [:variants_grid]
        end

        group :photos do
          fields [:photos_box]
        end

        group :parts do
          fields [:parts_box, :add_part, :set_price_way, :set_percent_off]

          ui do
            columns 1
          end
        end

        group :custom do
          fields [:custom]

          ui do
            columns 1
          end
        end

        group :status do
          fields [:status_to]
        end

        group :tile do
          fields [:color, :icon]

          ui do
            columns 1
          end
        end

        group :where do
          fields [:type, :collection_ids]

          ui do
            columns 1
          end
        end

        group :beside do
          fields [:related_way, :related_box, :add_related]

          ui do
            columns 1
          end
        end

        group :stock do
          fields [:count_stock, :sold_out_way, :pre_order_ship_by, :pre_order_cap]

          ui do
            columns 1
          end
        end

        group :listing do
          fields [:listing]
        end

        group :kind do
          fields [:kind, :kind_data, :taxed, :customs_code]

          ui do
            columns 1
          end
        end
      end

      fields do
        field :draft, ProductDraft.Words do
          virtual true
          derive_value &Draft.from/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Name and text") end
          end
        end

        field :variants_grid, ProductDraft.Grid do
          virtual true

          ui do
            label fn -> dgettext("mishka_gervaz", "Variants") end
          end
        end

        field :photos_box, ProductDraft.Photos do
          virtual true

          ui do
            label fn -> dgettext("mishka_gervaz", "Photos") end
          end
        end

        field :parts_box, ProductDraft.Parts do
          virtual true

          ui do
            label fn -> dgettext("mishka_gervaz", "Parts of the set") end
          end
        end

        field :add_part, :relation do
          virtual true
          resource MishkaCommerce.Catalogue.Variant
          mode :search
          page_size 10
          load_action {:read, :read}
          load &Words.parts_to_add/2
          search_field :known_as
          display_field &Words.part_label/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Add a part") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Part of a name, an option or a SKU")
            end

            empty_text fn -> dgettext("mishka_gervaz", "No variant matches") end
          end
        end

        field :set_price_way, :choice_cards do
          options &Words.price_ways/0
          visible &Held.set?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Price of the set") end
          end
        end

        field :set_percent_off, :number do
          min 0
          max 90
          visible &Held.follows_parts?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Percent off") end
            suffix "%"
          end
        end

        field :custom, CustomFields do
          options &CustomFields.of_product/1
          visible &CustomFields.of_product?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Custom fields") end
          end
        end

        field :status_to, :choice_cards do
          virtual true
          default "draft"
          derive_value fn product -> to_string(product.status) end
          options &Words.states/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Status") end
          end
        end

        field :color, Color do
          ui do
            label fn -> dgettext("mishka_gervaz", "Colour") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "An option value with a colour of its own, such as Moss, shows that one."
              )
            end
          end
        end

        field :icon, IconPick do
          ui do
            label fn -> dgettext("mishka_gervaz", "Icon") end
          end
        end

        field :type, :combobox do
          options &Words.types/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Type") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Drinkware") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Your own word for what it is. Lists and reports sort by it."
              )
            end
          end
        end

        field :collection_ids, :multi_select do
          virtual true
          options &Words.collections/1
          visible &Words.collections?/1
          derive_value &Words.in_collections/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Collections kept by hand") end

            description fn ->
              dgettext("mishka_gervaz", "It goes to the end of each one you tick.")
            end
          end
        end

        field :related_way, :choice_cards do
          options &Words.related_ways/0

          ui do
            label fn -> dgettext("mishka_gervaz", "Who chooses them") end
          end
        end

        field :related_box, ProductDraft.Related do
          virtual true
          visible &Words.by_hand?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Products beside it") end
          end
        end

        field :add_related, :relation do
          virtual true
          resource MishkaCommerce.Catalogue.Product
          mode :search
          page_size 10
          load_action {:read, :read}
          load &Words.products_to_add/2
          search_field :known_as
          display_field &Words.product_label/1
          visible &Words.by_hand?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Find a product to add") end
            placeholder fn -> dgettext("mishka_gervaz", "Part of a name") end
            empty_text fn -> dgettext("mishka_gervaz", "No other product matches") end
          end
        end

        field :count_stock, :toggle do
          visible &Words.goods?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Count the stock") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Off for things that never run out, such as a made-to-order piece."
              )
            end

            extra %{look: :row}
          end
        end

        field :sold_out_way, :choice_cards do
          options &Words.sold_out_ways/0
          visible &Held.counted?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "When a variant is sold out") end
          end
        end

        field :pre_order_ship_by, :date do
          visible &Held.pre_order?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Ships by") end
          end
        end

        field :pre_order_cap, :number do
          min 1
          max 99_999
          visible &Held.pre_order?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Pre-orders at most") end
            placeholder fn -> dgettext("mishka_gervaz", "no limit") end
          end
        end

        field :listing, ProductDraft.Listing do
          virtual true

          ui do
            label fn -> dgettext("mishka_gervaz", "Search listing") end
          end
        end

        field :kind, :choice_cards do
          options &Words.kinds/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Kind of product") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Physical goods are built in. Other kinds come with the plugins the store has on."
              )
            end
          end
        end

        field :kind_data, KindFields do
          options &KindFields.options/1
          visible &Held.kind_asks?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Settings of this kind") end
          end
        end

        field :taxed, :toggle do
          virtual true
          default true
          derive_value fn product -> product.tax_kind != "none" end

          ui do
            label fn -> dgettext("mishka_gervaz", "Charge tax on this product") end

            description fn ->
              dgettext("mishka_gervaz", "Off for what is free of tax where you sell.")
            end

            extra %{look: :row}
          end
        end

        field :customs_code, :text do
          visible &Words.goods?/1

          ui do
            label fn ->
              dgettext("mishka_gervaz", "Customs code, for parcels that leave the country")
            end

            placeholder fn -> dgettext("mishka_gervaz", "such as 6912.00") end
          end
        end
      end

      hooks do
        on_error &Submit.on_error/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Editor
      end
    end
  end
end
