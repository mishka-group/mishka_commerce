# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.StockMark do
  @moduledoc """
  Whether a variant is in stock, low or sold out, as it was last told. It is what makes a crossing told
  once: the trigger `:look` compares it with the numbers and writes the new state where the old one still
  is, and only what changed it tells `commerce:stock:ran_low` or `commerce:stock:came_back`.

  `state` counts what is not sold: the shelf without what orders took and what was sold ahead. Units a
  checkout keeps for some minutes count as there, so a buyer who comes and goes tells nobody anything.
  A list compares with what can be sold right now instead (`MishkaCommerce.Stock.Shelf.state`).

  The trigger runs as soon as something moved the variant over its line
  (`MishkaCommerce.Stock.Signals.look/2`), and every minute over the store's variants for what was missed.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshOban],
    fragments: [
      MishkaCommerce.Stock.Fragments.Kept,
      MishkaCommerce.Resources.Fragments.StockPolicies
    ]

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCommerce.Resources.Changes.Tell
  alias MishkaCommerce.Stock.Changes.Look

  postgres do
    table "mishka_commerce_stock_marks"

    references do
      reference :variant, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
    end
  end

  oban do
    triggers do
      trigger :look do
        action :system_look
        read_action :system_moved
        use_tenant_from_record? true
        where expr(state != now_state)
        scheduler_cron "* * * * *"
        queue :commerce
        max_attempts 5
        scheduler_module_name MishkaCommerce.Stock.StockMark.LookScheduler
        worker_module_name MishkaCommerce.Stock.StockMark.LookWorker
      end
    end
  end

  actions do
    read :system_moved do
      description "The variants of every store that crossed a line nobody was told of."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    create :system_open do
      description "The mark of a variant nobody counted yet."
      accept [:variant_id]
      upsert? true
      upsert_identity :one_a_variant
      upsert_fields [:updated_at]
    end

    update :system_look do
      description "Writes down where the variant stands now."
      require_atomic? false
      change Look
      change {Tell, news: &Look.news/1}
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action([:system_moved, :system_open, :system_look]) do
      forbid_if always()
    end
  end

  attributes do
    attribute :state, :atom do
      allow_nil? false
      default :sold_out
      public? true
      constraints one_of: [:in_stock, :low, :sold_out]
    end

    attribute :ran_low_at, :utc_datetime_usec do
      public? true
      description "When it last ran low or out."
    end

    attribute :came_back_at, :utc_datetime_usec, public?: true
  end

  relationships do
    belongs_to :variant, MishkaCommerce.Catalogue.Variant do
      allow_nil? false
      attribute_public? true
    end

    has_many :levels, MishkaCommerce.Stock.StockLevel do
      source_attribute :variant_id
      destination_attribute :variant_id
    end

    has_many :taken, MishkaCommerce.Stock.HoldLine do
      source_attribute :variant_id
      destination_attribute :variant_id
      filter expr(not ahead and quantity > 0 and hold.state == :taken)
    end
  end

  calculations do
    calculate :unsold,
              :integer,
              expr(
                (sum(levels, field: :on_shelf, authorize?: false) || 0) -
                  (sum(levels, field: :pre_ordered, authorize?: false) || 0) -
                  (sum(taken, field: :quantity, authorize?: false) || 0)
              )

    calculate :now_state,
              :atom,
              expr(
                cond do
                  unsold <= 0 -> :sold_out
                  unsold <= variant.low_from -> :low
                  true -> :in_stock
                end
              ) do
      constraints one_of: [:in_stock, :low, :sold_out]
    end
  end

  identities do
    identity :one_a_variant, [:variant_id]
  end
end
