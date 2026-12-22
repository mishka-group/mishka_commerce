# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.HoldLine do
  @moduledoc """
  The units a `MishkaCommerce.Stock.Hold` keeps of one variant at one place. A set is held as its parts.
  A line that is `ahead` is a pre-order: it is counted in `StockLevel.pre_ordered` and has no unit on the
  shelf yet.

  `quantity` is what it keeps now: it goes down as units ship and to nothing as the hold ends. So what a level
  holds is the sum of its lines, which `MishkaCommerce.Stock.Check` compares.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Stock.Fragments.Kept,
      MishkaCommerce.Resources.Fragments.StockPolicies
    ]

  postgres do
    table "mishka_commerce_stock_hold_lines"

    references do
      reference :hold, on_delete: :delete
      reference :variant, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
      reference :location, on_delete: :nothing, match_with: [site_id: :site_id], match_type: :full
    end

    check_constraints do
      check_constraint :quantity, "stock_hold_line_quantity",
        check: "quantity >= 0",
        message: "is less than nothing"
    end

    custom_indexes do
      index [:variant_id], where: "quantity > 0"
    end
  end

  actions do
    create :system_keep do
      description "Sets how many units of a variant at a place the hold keeps."
      accept [:hold_id, :variant_id, :location_id, :ahead, :quantity]
      upsert? true
      upsert_identity :one_place
      upsert_fields [:quantity, :updated_at]
    end

    update :system_empty do
      description "Keeps nothing any more, as the hold ends."
      change set_attribute(:quantity, 0)
    end
  end

  policies do
    policy action([:system_keep, :system_empty]) do
      forbid_if always()
    end
  end

  attributes do
    attribute :quantity, :integer, allow_nil?: false, public?: true
    attribute :ahead, :boolean, allow_nil?: false, default: false, public?: true
  end

  relationships do
    belongs_to :hold, MishkaCommerce.Stock.Hold, allow_nil?: false, attribute_public?: true

    belongs_to :variant, MishkaCommerce.Catalogue.Variant do
      allow_nil? false
      attribute_public? true
    end

    belongs_to :location, MishkaCommerce.Stock.Location do
      allow_nil? false
      attribute_public? true
    end
  end

  identities do
    identity :one_place, [:hold_id, :variant_id, :location_id, :ahead]
  end
end
