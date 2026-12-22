# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.StockLevel do
  @moduledoc """
  What one place holds of one variant:

    * `on_shelf`, the units there. It is the sum of the variant's `MishkaCommerce.Stock.StockMove` at the place;
    * `held`, how many of them a checkout or an order that has not left keeps
      (`MishkaCommerce.Stock.Hold`);
    * `pre_ordered`, units sold before they arrived. They are counted at the Shop alone, and the next
      units that come in are theirs.

  A buyer can have `on_shelf - held - pre_ordered` over all places, never less than nothing.

  Nobody writes a level: it moves by `:system_shift`, one atomic update whose filter says there is
  enough (ADR 0006), and the database refuses more held than there is.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    notifiers: [Ash.Notifier.PubSub],
    fragments: [
      MishkaCommerce.Stock.Fragments.Kept,
      MishkaCommerce.Resources.Fragments.StockPolicies
    ]

  postgres do
    table "mishka_commerce_stock_levels"

    references do
      reference :variant, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
      reference :location, on_delete: :nothing, match_with: [site_id: :site_id], match_type: :full
    end

    check_constraints do
      check_constraint :on_shelf, "stock_level_on_shelf",
        check: "on_shelf BETWEEN 0 AND 99999",
        message: "is not between 0 and 99,999"

      check_constraint :held, "stock_level_held",
        check: "held BETWEEN 0 AND on_shelf",
        message: "is more than there is"

      check_constraint :pre_ordered, "stock_level_pre_ordered",
        check: "pre_ordered >= 0",
        message: "is less than nothing"
    end

    custom_indexes do
      index [:location_id], where: "on_shelf > 0"
    end
  end

  actions do
    create :system_open do
      description "The level of a variant at a place it was never at, empty."
      accept [:variant_id, :location_id]
      upsert? true
      upsert_identity :one_place
      upsert_fields [:updated_at]
    end

    update :system_shift do
      description "Moves the numbers by what is given, in one statement."

      argument :on_shelf, :integer, allow_nil?: false, default: 0
      argument :held, :integer, allow_nil?: false, default: 0
      argument :pre_ordered, :integer, allow_nil?: false, default: 0

      change atomic_update(:on_shelf, expr(on_shelf + ^arg(:on_shelf)))
      change atomic_update(:held, expr(held + ^arg(:held)))
      change atomic_update(:pre_ordered, expr(pre_ordered + ^arg(:pre_ordered)))
    end
  end

  policies do
    policy action([:system_open, :system_shift]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :update, ["stock_shelf", [nil, :site_id], "updated"]
    publish_all :update, ["area", "stock", "changed"]
  end

  attributes do
    attribute :on_shelf, :integer, allow_nil?: false, default: 0, public?: true
    attribute :held, :integer, allow_nil?: false, default: 0, public?: true
    attribute :pre_ordered, :integer, allow_nil?: false, default: 0, public?: true
  end

  relationships do
    belongs_to :variant, MishkaCommerce.Catalogue.Variant do
      allow_nil? false
      attribute_public? true
    end

    belongs_to :location, MishkaCommerce.Stock.Location do
      allow_nil? false
      attribute_public? true
    end

    has_many :moves, MishkaCommerce.Stock.StockMove do
      source_attribute :variant_id
      destination_attribute :variant_id
      filter expr(location_id == parent(location_id))
    end

    has_many :kept_lines, MishkaCommerce.Stock.HoldLine do
      source_attribute :variant_id
      destination_attribute :variant_id
      filter expr(location_id == parent(location_id) and quantity > 0)
    end
  end

  aggregates do
    sum :moves_total, :moves, :quantity, default: 0

    sum :kept_total, :kept_lines, :quantity do
      default 0
      filter expr(not ahead)
    end

    sum :ahead_total, :kept_lines, :quantity do
      default 0
      filter expr(ahead)
    end
  end

  identities do
    identity :one_place, [:variant_id, :location_id]
  end
end
