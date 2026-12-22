# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Bundle do
  @moduledoc """
  A part of a set: so many units of a variant of another product. A product with one is a set. It has one
  variant, which it is sold and priced as, and no stock: what it can sell follows its parts
  (`MishkaCommerce.Catalogue.ToSell`).

  A part is never a set itself, and a variant that is in a set can't be removed. Written from the
  product only (`MishkaCommerce.Catalogue.Fragments.Part`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Resources.Fragments.CataloguePolicies,
      MishkaCommerce.Catalogue.Fragments.Part
    ]

  postgres do
    table "mishka_commerce_bundles"

    references do
      reference :part_shelf, ignore?: true

      reference :part_variant,
        on_delete: :nothing,
        match_with: [site_id: :site_id],
        match_type: :full,
        index?: true
    end
  end

  actions do
    create :create do
      description "Puts a part in the set."
      primary? true
      accept [:product_id, :part_variant_id, :quantity, :position]
    end

    update :update do
      description "Changes how many of the part are in the set."
      primary? true
      require_atomic? false
      accept [:quantity, :position]
    end

    read :public_read do
      description "What a visitor may read: what is in the live sets."
      filter expr(product.status == :live)
      prepare build(sort: [:position])
    end
  end

  policies do
    policy action(:public_read) do
      authorize_if always()
    end
  end

  attributes do
    attribute :quantity, :integer do
      allow_nil? false
      default 1
      public? true
      constraints min: 1, max: 99
    end

    attribute :position, :integer do
      allow_nil? false
      default 0
      public? true
    end
  end

  relationships do
    belongs_to :part_shelf, MishkaCommerce.Stock.Shelf do
      source_attribute :part_variant_id
      define_attribute? false
    end

    belongs_to :part_variant, MishkaCommerce.Catalogue.Variant do
      allow_nil? false
      attribute_public? true
    end

    belongs_to :public_part_variant, MishkaCommerce.Catalogue.Variant do
      source_attribute :part_variant_id
      define_attribute? false
      read_action :public_read
      public? true
      filterable? false
      sortable? false
    end
  end

  calculations do
    calculate :makes,
              :integer,
              expr(
                if(part_shelf.product.count_stock,
                  do: fragment("GREATEST(?, 0) / ?", part_shelf.units, quantity),
                  else: nil
                )
              ) do
      description "How many sets the part's units allow. Nothing for a part nobody counts."
    end
  end

  identities do
    identity :unique_part, [:product_id, :part_variant_id]
  end
end
