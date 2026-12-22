# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.BatchLine do
  @moduledoc "One variant of a `MishkaCommerce.Stock.Batch` and its units. The batch writes it."

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Stock.Fragments.Kept,
      MishkaCommerce.Resources.Fragments.StockPolicies
    ]

  postgres do
    table "mishka_commerce_batch_lines"

    references do
      reference :batch, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
      reference :variant, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
      reference :shelf, ignore?: true
    end

    custom_indexes do
      index [:variant_id]
    end
  end

  actions do
    create :system_write do
      description "A line of a batch, from the batch's own save."
      primary? true
      accept [:batch_id, :variant_id, :quantity, :position]
    end
  end

  policies do
    policy action(:system_write) do
      forbid_if always()
    end
  end

  attributes do
    attribute :quantity, :integer do
      allow_nil? false
      public? true
      constraints min: 1, max: 9_999
    end

    attribute :position, :integer, allow_nil?: false, default: 0, public?: true
  end

  relationships do
    belongs_to :batch, MishkaCommerce.Stock.Batch, allow_nil?: false, attribute_public?: true

    belongs_to :variant, MishkaCommerce.Catalogue.Variant do
      allow_nil? false
      attribute_public? true
    end

    belongs_to :shelf, MishkaCommerce.Stock.Shelf do
      source_attribute :variant_id
      define_attribute? false
    end
  end

  identities do
    identity :one_a_variant, [:batch_id, :variant_id]
  end
end
