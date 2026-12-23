# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.StockMove do
  @moduledoc """
  One change of what a place holds: which variant, where, how many units and why, who did it, and how
  many there were `before` and `after`. The log is only written to. A level is the sum of its moves, which
  `MishkaCommerce.Stock.Check` compares.

  Holding units for a buyer moves nothing on the shelf, so it writes no line; shipping them does.

  ## Kinds

  `start`, `received`, `counted`, `damaged`, `gift` and `correction` are a person's. `sold` and
  `returned` are an order's. `moved_out` and `moved_in` are the two halves of a move between places.

  What was done in one go shares a `group_id`: a count of the shelf, a batch, both halves of a move. An
  undo writes the opposite moves, with `undoes_id` the group it undid, and a group is undone once. A move
  that was undone, and its undo, stay here and leave the log a person reads (`:log`).

  `source_type` and `source_id` say what a move belongs to (`"batch"`, `"shipment"`, `"return"`). One
  source writes one move for a variant at a place, so a job that runs again changes nothing.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    notifiers: [Ash.Notifier.PubSub],
    fragments: [
      MishkaCommerce.Stock.Fragments.MoveTable,
      MishkaCommerce.Stock.Fragments.Kept,
      MishkaCommerce.Stock.Fragments.AtPlace,
      MishkaCommerce.Resources.Fragments.StockPolicies
    ]

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Events
  alias MishkaCommerce.Resources.Calculations.{DoneBy, StoreTime}
  alias MishkaCommerce.Resources.Changes.Tell
  alias MishkaCommerce.Stock.Actions.ByHand

  @by_hand [:start, :received, :counted, :damaged, :gift, :correction]
  @kinds @by_hand ++ [:sold, :returned, :moved_out, :moved_in]
  @fields [
    :variant_id,
    :location_id,
    :kind,
    :quantity,
    :before,
    :after,
    :note,
    :actor_id,
    :group_id,
    :undoes_id,
    :source_type,
    :source_id
  ]

  postgres do
    table "mishka_commerce_stock_moves"

    identity_wheres_to_sql one_source: "source_id IS NOT NULL",
                           undone_once: "undoes_id IS NOT NULL"

    references do
      reference :actor, ignore?: true
    end

    custom_indexes do
      index [:inserted_at]
      index [:variant_id, :inserted_at]

      index [:variant_id, :inserted_at],
        name: "mishka_commerce_stock_moves_sold_index",
        all_tenants?: true,
        where: "kind = 'sold'",
        include: ["quantity"]

      index [:group_id]
    end
  end

  actions do
    for {name, master?} <- [log: false, master_log: true] do
      read name do
        description "The changes a person reads, newest first, a move between places as one line."
        argument :way, :atom, constraints: [one_of: [:hand, :orders]]
        argument :variant_id, :uuid
        pagination offset?: true, keyset?: true, required?: false, countable: true
        filter expr(kind != :moved_in and not (kind == :moved_out and undone))

        filter expr(
                 is_nil(^arg(:way)) or
                   (^arg(:way) == :orders and kind in [:sold, :returned]) or
                   (^arg(:way) == :hand and kind not in [:sold, :returned])
               )

        filter expr(is_nil(^arg(:variant_id)) or variant_id == ^arg(:variant_id))

        prepare build(
                  sort: [inserted_at: :desc, id: :desc],
                  load: [location: [:name], shelf: [:name, :look]]
                )

        multitenancy if(master?, do: :bypass_all, else: :enforce)
        validate {TenantContext, require_master: master?}
      end
    end

    for {name, master?} <- [undo: false, master_undo: true] do
      update name do
        description "Undoes what was done with this move in one go."
        accept []
        require_atomic? false
        multitenancy if(master?, do: :bypass, else: :enforce)
        validate {TenantContext, require_master: master?}
        manual {ByHand, does: :undo}
      end
    end

    create :system_write do
      description "Writes a change down, from the change itself."
      primary? true
      accept @fields
      change {Tell, notice: Events.stock_moved(), payload: :move}
    end
  end

  policies do
    policy action(:system_write) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["stock_move", [nil, :site_id], "created"]
  end

  attributes do
    attribute :kind, :atom do
      allow_nil? false
      public? true
      constraints one_of: @kinds
    end

    attribute :quantity, :integer do
      allow_nil? false
      public? true
      description "The units that came, or, below nothing, that went."
    end

    attribute :before, :integer, allow_nil?: false, public?: true
    attribute :after, :integer, allow_nil?: false, public?: true

    attribute :note, :string do
      public? true
      constraints max_length: 120
    end

    attribute :actor_id, :uuid do
      public? true
      description "The person who did it. Nothing for what the shop did by itself."
    end

    attribute :group_id, :uuid, allow_nil?: false, public?: true
    attribute :undoes_id, :uuid, public?: true
    attribute :source_type, :string, public?: true, constraints: [max_length: 40]
    attribute :source_id, :string, public?: true, constraints: [max_length: 120]
  end

  relationships do
    belongs_to :actor, MishkaCmsCore.Accounts.User do
      domain MishkaCmsCore.Accounts
      define_attribute? false
    end

    has_many :undoing, __MODULE__ do
      source_attribute :group_id
      destination_attribute :undoes_id
    end

    has_one :other_half, __MODULE__ do
      source_attribute :group_id
      destination_attribute :group_id
      filter expr(kind == :moved_in and parent(kind) == :moved_out)
      from_many? true
    end
  end

  calculations do
    calculate :undone,
              :boolean,
              expr(not is_nil(undoes_id) or exists(undoing, true))

    calculate :by, :term, {DoneBy, of: :actor_id} do
      description "Who changed it, for a reader of the log who may not open the people of the site."
    end

    calculate :store_time, :term, {StoreTime, of: :inserted_at} do
      description "When it changed, on the clock of the store."
    end
  end

  aggregates do
    first :to_place, [:other_half, :location], :name do
      multitenancy :bypass
      description "Where a move between places went."
    end
  end

  identities do
    identity :one_source, [:source_type, :source_id, :variant_id, :location_id, :kind] do
      where expr(not is_nil(source_id))
    end

    identity :undone_once, [:undoes_id, :variant_id, :location_id] do
      where expr(not is_nil(undoes_id))
    end
  end

  @doc "The kinds a person writes."
  @spec by_hand() :: [atom()]
  def by_hand, do: @by_hand

  @doc "The kinds of a change a person makes: those they write, and a move between places."
  @spec by_a_person() :: [atom()]
  def by_a_person, do: @by_hand ++ [:moved_out, :moved_in]
end
