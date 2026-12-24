# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Domain do
  @moduledoc """
  The catalogue's part of the domain (`MishkaCommerce`): products and their parts, and collections.

  What starts with `public_` is for anybody and gives live rows only. The rest needs
  `admin:dashboard:commerce:catalogue`. What does many rows at once is in `MishkaCommerce.Catalogue`.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Catalogue.Product do
      define :list_products, action: :read
      define :get_product, action: :read, get_by: [:id]
      define :list_product_types, action: :types
      define :create_product, action: :create
      define :update_product, action: :update
      define :duplicate_product, action: :duplicate, args: [:product_id]
      define :set_product_language, action: :set_language, args: [:language, :state]
      define :publish_product, action: :publish
      define :unpublish_product, action: :unpublish
      define :hide_product, action: :hide
      define :archive_product, action: :archive
      define :restore_product, action: :restore
      define :save_product_fields, action: :save_fields, args: [:custom]
      define :delete_product, action: :destroy
      define :public_products, action: :public_read
      define :public_product, action: :public_get, args: [:id]
      define :public_products_in_collection, action: :public_in_collection, args: [:slug]
    end

    resource MishkaCommerce.Catalogue.ProductText do
      define :public_product_text, action: :public_by_slug, args: [:language, :slug]
      define :former_product_text, action: :public_by_former_slug, args: [:language, :slug]
    end

    resource MishkaCommerce.Catalogue.ProductType
    resource MishkaCommerce.Catalogue.OptionType

    resource MishkaCommerce.Catalogue.Variant do
      define :list_variants, action: :read
      define :get_variant, action: :read, get_by: [:id]
      define :reprice_variant, action: :reprice
      define :save_variant_fields, action: :save_fields, args: [:custom]
      define :set_low_mark, action: :set_low_mark, args: [:low_from]
      define :public_variants, action: :public_by_ids, args: [:ids]
    end

    resource MishkaCommerce.Catalogue.Photo
    resource MishkaCommerce.Catalogue.Bundle
    resource MishkaCommerce.Catalogue.RelatedProduct

    resource MishkaCommerce.Catalogue.Collection do
      define :list_collections, action: :list
      define :get_collection, action: :list, get_by: [:id]
      define :master_get_collection, action: :master_list, get_by: [:id]
      define :create_collection, action: :create
      define :update_collection, action: :update
      define :save_collection_fields, action: :save_fields, args: [:custom]
      define :arrange_collection, action: :arrange
      define :show_collection, action: :show
      define :add_to_collection, action: :add_products, args: [:product_ids]
      define :take_from_collection, action: :take_out, args: [:product_id]
      define :place_in_collection, action: :place, args: [:product_id, :to]
      define :add_collection_rule, action: :add_rule, args: [:rules]
      define :drop_collection_rule, action: :drop_rule, args: [:rule]
      define :move_collection_in_menu, action: :move_in_menu, args: [:to]
      define :remove_collection, action: :remove
      define :restore_collection, action: :restore
      define :system_lock_collection, action: :system_lock, args: [:id], not_found_error?: false
      define :public_collections, action: :public_read
      define :public_menu_collections, action: :public_menu
      define :public_collection, action: :public_by_slug, args: [:slug], not_found_error?: false
    end

    resource MishkaCommerce.Catalogue.CollectionItem
    resource MishkaCommerce.Catalogue.CollectionRow
    resource MishkaCommerce.Catalogue.CollectionFile
    resource MishkaCommerce.Catalogue.CollectionsFile
    resource MishkaCommerce.Catalogue.MenuEntry
    resource MishkaCommerce.Catalogue.AddForm
    resource MishkaCommerce.Catalogue.RuleForm

    resource MishkaCommerce.Catalogue.KeptEdit do
      define :kept_edit,
        action: :of_product,
        args: [{:optional, :product_id}],
        get?: true,
        not_found_error?: false

      define :keep_edit, action: :keep
      define :throw_edit_away, action: :throw_away
    end
  end
end
