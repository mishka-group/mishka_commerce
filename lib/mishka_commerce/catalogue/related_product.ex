# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.RelatedProduct do
  @moduledoc """
  A product shown beside another: chosen by hand (`source: :hand`) in the order a person gave, or
  counted from what is bought together (`:bought_together`, written by the shop's own numbers). Which of
  the two a product shows is its `related_way`.

  Written from the product only (`MishkaCommerce.Catalogue.Fragments.Part`), and by the system for what
  is bought together (`:system_bought_together`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Resources.Fragments.CataloguePolicies,
      MishkaCommerce.Catalogue.Fragments.Part
    ]

  postgres do
    table "mishka_commerce_related_products"

    references do
      reference :related_product,
        on_delete: :delete,
        match_with: [site_id: :site_id],
        match_type: :full,
        index?: true
    end
  end

  actions do
    create :create do
      description "Shows a product beside this one, chosen by hand."
      primary? true
      accept [:product_id, :related_product_id, :position]
    end

    create :system_bought_together do
      description "Keeps that two products are bought together, with their place."
      accept [:product_id, :related_product_id, :position]
      upsert? true
      upsert_identity :unique_pair
      upsert_fields [:position]
      change set_attribute(:source, :bought_together)
    end

    update :update do
      description "Moves it among the ones beside it."
      primary? true
      require_atomic? false
      accept [:position]
    end

    read :public_read do
      description "What a visitor may read: the live products beside the live ones."
      filter expr(product.status == :live and related_product.status == :live)
      prepare build(sort: [:position])
    end
  end

  policies do
    policy action(:public_read) do
      authorize_if always()
    end

    policy action(:system_bought_together) do
      forbid_if always()
    end
  end

  attributes do
    attribute :source, :atom do
      allow_nil? false
      default :hand
      public? true
      constraints one_of: [:hand, :bought_together]
    end

    attribute :position, :integer do
      allow_nil? false
      default 0
      public? true
    end
  end

  relationships do
    belongs_to :related_product, MishkaCommerce.Catalogue.Product do
      allow_nil? false
      attribute_public? true
    end

    belongs_to :public_related_product, MishkaCommerce.Catalogue.Product do
      source_attribute :related_product_id
      define_attribute? false
      read_action :public_read
      public? true
      filterable? false
      sortable? false
    end
  end

  identities do
    identity :unique_pair, [:product_id, :related_product_id, :source]
  end
end
