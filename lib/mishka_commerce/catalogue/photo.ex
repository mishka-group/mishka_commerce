# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Photo do
  @moduledoc """
  A picture of a product: a row that points at the site's media library, so Commerce keeps no file of
  its own. The first by `position` is the main one, and a photo may show one variant.

  `picture` is the file as the core draws it (`MishkaCmsCore.Runtime.Media.Picture.picture/1`), nil once
  the file is thrown away. It is read once for a whole list
  (`MishkaCommerce.Catalogue.Calculations.Picture`).

  Written from the product only (`MishkaCommerce.Catalogue.Fragments.Part`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Resources.Fragments.CataloguePolicies,
      MishkaCommerce.Catalogue.Fragments.Part
    ]

  @fields [:media_id, :variant_id, :alt, :position]

  postgres do
    table "mishka_commerce_photos"

    references do
      reference :media, on_delete: :delete

      reference :variant,
        on_delete: {:nilify, [:variant_id]},
        match_with: [site_id: :site_id],
        match_type: :simple,
        index?: true
    end

    custom_indexes do
      index [:product_id, :position]
      index [:media_id], all_tenants?: true
    end
  end

  actions do
    create :create do
      description "Puts a picture of the library on the product."
      primary? true
      accept [:product_id | @fields]
    end

    update :update do
      description "Changes what a picture says, what it shows or its place."
      primary? true
      require_atomic? false
      accept @fields
    end

    read :public_read do
      description "What a visitor may see: the pictures of the live products."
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
    attribute :alt, :string do
      public? true
      constraints max_length: 160
      description "What the picture shows, for a person who does not see it."
    end

    attribute :position, :integer do
      allow_nil? false
      default 0
      public? true
    end
  end

  relationships do
    belongs_to :media, MishkaCmsCore.Runtime.Media do
      domain MishkaCmsCore.Runtime
      allow_nil? false
      attribute_public? true
    end

    belongs_to :variant, MishkaCommerce.Catalogue.Variant do
      attribute_public? true
    end
  end

  calculations do
    calculate :picture, :map, MishkaCommerce.Catalogue.Calculations.Picture do
      public? true
    end
  end
end
