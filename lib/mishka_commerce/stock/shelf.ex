# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Shelf do
  @moduledoc """
  A variant as whoever keeps the shelf sees it: the rows of `MishkaCommerce.Catalogue.Variant` with the
  numbers of the stock, under the stock's own permission. It is the list of the Stock page, and what the
  lists of products filter and count by.

    * `on_shelf`, `held`, `pre_ordered`: the sums over the store's places;
    * `to_sell`: what a buyer can have now. For a set, what its parts allow;
    * `state`: `:sold_out` at nothing, `:low` from the variant's own `low_from` down, else `:in_stock`;
    * `coming`: the units of batches on their way; `waiting`: the buyers who asked to be told;
    * `sold_lately`: the units shipped in 30 days, and `lasts`, the days `to_sell` lasts at that pace.

  What a variant costs is guarded as in the catalogue: it is for who keeps the products, and nobody filters or
  sorts by it.

  Everything is counted in the database in one query, whatever the number of rows, so a list sorts and
  filters by it. The one thing changed here is `low_from`; units move through
  `MishkaCommerce.Stock.StockMove`. A product whose stock nobody counts is not in it.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Stock.Fragments.ShelfTable,
      MishkaCommerce.Stock.Fragments.Kept,
      MishkaCommerce.Resources.Fragments.StockPolicies
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Events
  alias MishkaCommerce.Resources.Changes.Ask
  alias MishkaCommerce.Stock.Actions.{ByHand, LowFrom}
  alias MishkaCommerce.Stock.Calculations.{ByPlace, Called}
  alias MishkaCommerce.Stock.Preparations.ShelfList

  @catalogue ["admin:dashboard:commerce:catalogue", "admin:api:commerce:catalogue"]

  postgres do
    table "mishka_commerce_variants"
    migrate? false
  end

  actions do
    read :list do
      description "The counted variants of the store, for the Stock page."
      argument :tab, :atom, constraints: [one_of: [:sold_out, :low, :held, :coming]]
      argument :mark, :atom, constraints: [one_of: [:reorder, :waiting]]
      argument :text, :string, constraints: [max_length: 200]
      pagination offset?: true, keyset?: true, required?: false, countable: true
      validate {TenantContext, require_master: false}
      prepare ShelfList
    end

    read :master_list do
      description "The counted variants of every store, for a master."
      multitenancy :bypass_all
      argument :tab, :atom, constraints: [one_of: [:sold_out, :low, :held, :coming]]
      argument :mark, :atom, constraints: [one_of: [:reorder, :waiting]]
      argument :text, :string, constraints: [max_length: 200]
      pagination offset?: true, keyset?: true, required?: false, countable: true
      validate {TenantContext, require_master: true}
      prepare ShelfList
    end

    for {name, master?} <- [change_stock: false, master_change_stock: true] do
      update name do
        description "Adds units, takes some away, or sets what was counted."
        accept []
        require_atomic? false
        multitenancy if(master?, do: :bypass, else: :enforce)

        argument :way, :atom do
          allow_nil? false
          default :add
          constraints one_of: [:add, :take, :set]
        end

        argument :units, :integer, allow_nil?: false, constraints: [min: 0, max: 99_999]

        argument :kind, :atom do
          allow_nil? false
          default :counted
          constraints one_of: [:start, :received, :counted, :damaged, :gift, :correction]
        end

        argument :note, :string, constraints: [max_length: 120]
        argument :location_id, :uuid
        argument :seen, :integer
        validate {TenantContext, require_master: master?}

        change {Ask,
                question: Events.stock_before_move(), payload: &__MODULE__.asked/2, on: :units}

        manual {ByHand, does: :change}
      end
    end

    for {name, master?} <- [move_stock: false, master_move_stock: true] do
      update name do
        description "Moves units from one place of the store to another."
        accept []
        require_atomic? false
        multitenancy if(master?, do: :bypass, else: :enforce)
        argument :from_id, :uuid, allow_nil?: false
        argument :to_id, :uuid, allow_nil?: false
        argument :units, :integer, allow_nil?: false, constraints: [min: 1, max: 99_999]
        validate {TenantContext, require_master: master?}

        change {Ask,
                question: Events.stock_before_move(), payload: &__MODULE__.asked/2, on: :units}

        manual {ByHand, does: :move}
      end
    end

    for {name, master?} <- [set_low_from: false, master_set_low_from: true] do
      update name do
        description "Changes the number a variant counts as low from. 0 turns the warning off."
        accept [:low_from]
        require_atomic? false
        multitenancy if(master?, do: :bypass, else: :enforce)
        validate {TenantContext, require_master: master?}

        validate compare(:low_from, less_than_or_equal_to: 999) do
          message dgettext_noop("errors", "is a whole number from 0 to 999")
        end

        manual LowFrom
      end
    end
  end

  field_policies do
    field_policy :cost_minor do
      authorize_if {AccessPermissions, permissions: @catalogue}
    end

    field_policy :* do
      authorize_if always()
    end
  end

  attributes do
    attribute :sku, :string, public?: true
    attribute :option_values, :map, public?: true
    attribute :barcode, :string, public?: true
    attribute :price_minor, :integer, public?: true

    attribute :cost_minor, :integer do
      public? true
      filterable? false
      sortable? false
      description "What it costs the store, for who keeps the products alone."
    end

    attribute :position, :integer, public?: true
    attribute :active, :boolean, public?: true
    attribute :version, :integer, public?: true

    attribute :low_from, :integer do
      allow_nil? false
      public? true
      constraints min: 0, max: 99_999
    end
  end

  relationships do
    belongs_to :product, MishkaCommerce.Catalogue.Product, attribute_public?: true

    has_many :parts, MishkaCommerce.Catalogue.Bundle do
      source_attribute :product_id
      destination_attribute :product_id
      sort position: :asc
    end

    has_many :levels, MishkaCommerce.Stock.StockLevel, destination_attribute: :variant_id

    has_many :coming_lines, MishkaCommerce.Stock.BatchLine do
      destination_attribute :variant_id
      filter expr(batch.state == :expected)
    end

    has_many :requests, MishkaCommerce.Stock.BackInStockRequest do
      destination_attribute :variant_id
      filter expr(state == :waiting and is_nil(mailbox.stopped_at))
    end

    has_many :late_sales, MishkaCommerce.Stock.StockMove do
      destination_attribute :variant_id
      filter expr(kind == :sold and inserted_at > ago(30, :day))
    end
  end

  calculations do
    calculate :look, :struct, {MishkaCommerce.Catalogue.Calculations.Look, of: :variant} do
      public? true
      filterable? false
      sortable? false
      constraints instance_of: MishkaCommerce.Catalogue.Look
      description "Its photo, or its tile: what every page draws of it."
    end

    calculate :units, :integer, expr(on_shelf - held - pre_ordered)

    calculate :to_sell,
              :integer,
              expr(if(is_set, do: set_units, else: fragment("GREATEST(?, 0)", units)))

    calculate :state,
              :atom,
              expr(
                cond do
                  is_nil(to_sell) -> :in_stock
                  to_sell <= 0 -> :sold_out
                  to_sell <= low_from -> :low
                  true -> :in_stock
                end
              ) do
      constraints one_of: [:in_stock, :low, :sold_out]
    end

    calculate :live, :boolean, expr(product.status == :live)
    calculate :draft, :boolean, expr(product.status == :draft)
    calculate :sold_out_way, :atom, expr(product.sold_out_way)

    calculate :all_gone,
              :boolean,
              expr(live and product.sold_out_way != :pre_order and product.sold_out) do
      description "Whether its product has nothing left, so a store that hides those does not show it."
    end

    calculate :lasts,
              :integer,
              expr(
                if(sold_lately < 0,
                  do: fragment("(? * 30) / -(?)", to_sell, sold_lately),
                  else: nil
                )
              ) do
      description "The days what is left lasts, at the pace of the last 30."
    end

    calculate :need,
              :integer,
              expr(
                cond do
                  state == :sold_out and live -> 0
                  state == :sold_out -> 1
                  not live -> 4
                  state == :low -> 2
                  true -> 3
                end
              ) do
      description "What needs somebody first: sold out (a draft after what is for sale), then low, then the rest."
    end

    calculate :name, :string, Called do
      description "What its product is called, in the main language of its store."
    end

    calculate :by_place, {:array, :map}, ByPlace do
      description "What of it is in each place of the store, the Shop first."
    end

    calculate :there, :integer do
      description "What of it is in the place `location_id` and no order holds."
      argument :location_id, :uuid, allow_nil?: false

      calculation expr(
                    first(levels,
                      field: :free,
                      query: [filter: expr(location_id == ^arg(:location_id))],
                      authorize?: false
                    ) || 0
                  )
    end

    calculate :found_by, :boolean do
      description "Whether `text` is in what its product is called, or in its own SKU, barcode or an option's value."
      argument :text, :string, allow_nil?: false, constraints: [max_length: 200]

      calculation expr(
                    product.called(text: ^arg(:text)) or
                      contains(string_downcase(sku), string_downcase(^arg(:text))) or
                      contains(string_downcase(barcode), string_downcase(^arg(:text))) or
                      fragment(
                        "EXISTS (SELECT 1 FROM jsonb_each_text(?) AS o(k, v) WHERE position(lower(?) in lower(o.v)) > 0)",
                        option_values,
                        ^arg(:text)
                      )
                  )
    end

    calculate :known_as,
              :string,
              expr(
                fragment(
                  "lower(concat_ws(' ', ?, ?, (SELECT string_agg(o.v, ' ') FROM jsonb_each_text(?) AS o(k, v))))",
                  name,
                  sku,
                  option_values
                )
              ) do
      description "What a picker of a variant searches in."
    end
  end

  aggregates do
    sum :on_shelf, :levels, :on_shelf, default: 0, authorize?: false, multitenancy: :bypass
    sum :held, :levels, :held, default: 0, authorize?: false, multitenancy: :bypass
    sum :pre_ordered, :levels, :pre_ordered, default: 0, authorize?: false, multitenancy: :bypass
    exists :is_set, :parts, authorize?: false, multitenancy: :bypass
    min :set_units, :parts, :makes, authorize?: false, multitenancy: :bypass
    sum :coming, :coming_lines, :quantity, default: 0, authorize?: false, multitenancy: :bypass
    count :waiting, :requests, authorize?: false, multitenancy: :bypass
    sum :sold_lately, :late_sales, :quantity, default: 0, authorize?: false, multitenancy: :bypass
  end

  identities do
    identity :one_per_store, [:id]
  end

  @doc "What the plugins are asked before a person changes or moves the units of one variant (`MishkaCommerce.Resources.Changes.Ask`)."
  @spec asked(Ash.Changeset.t(), struct() | nil) :: {:ok, %{move: map()}}
  def asked(%{data: %{id: id}, arguments: arguments}, actor) do
    about =
      arguments
      |> Map.take([:way, :units, :kind, :note, :from_id, :to_id, :location_id])
      |> Map.put_new(:kind, :moved)

    {:ok, %{move: Map.merge(about, %{variant_ids: [id], actor_id: actor && actor.id})}}
  end
end
