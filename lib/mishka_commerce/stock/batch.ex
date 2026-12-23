# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Batch do
  @moduledoc """
  Units that are on their way to a place of the store: what they are called, where they come from, the day
  they are expected, and its `lines`. `:receive` puts every line on the shelf in one transaction, one move
  a line (`MishkaCommerce.Stock.StockMove`), once: two people who press it together receive it once.

  `:undo_receive` takes them off again and expects the batch as before. It is refused when some were sold or
  held meanwhile.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshStateMachine, GuardedStruct.AshResource],
    notifiers: [Ash.Notifier.PubSub],
    fragments: [
      MishkaCommerce.Stock.Fragments.BatchTable,
      MishkaCommerce.Stock.Fragments.Kept,
      MishkaCommerce.Resources.Fragments.StockPolicies
    ]

  alias MishkaCmsCore.Runtime.Resources.Changes.TenantFromSite
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Events
  alias MishkaCommerce.Resources.Changes.Ask
  alias MishkaCommerce.Stock.Changes.{BatchLines, Expected, Receive}

  @fields [:name, :supplier, :note, :expected_on, :location_id]

  postgres do
    table "mishka_commerce_batches"

    references do
      reference :location,
        on_delete: :nothing,
        match_with: [site_id: :site_id],
        match_type: :simple
    end

    custom_indexes do
      index [:state, :expected_on]
    end
  end

  state_machine do
    initial_states [:expected]
    default_initial_state :expected

    transitions do
      transition :receive, from: :expected, to: :received
      transition :master_receive, from: :expected, to: :received
      transition :undo_receive, from: :received, to: :expected
      transition :master_undo_receive, from: :received, to: :expected
      transition :cancel, from: :expected, to: :cancelled
      transition :master_cancel, from: :expected, to: :cancelled
    end
  end

  guardedstruct do
    auto_wire true

    field :name, :string,
      derives: "sanitize(trim, squish) validate(string, not_empty_string, max_len=40)"

    field :supplier, :string,
      derives: "sanitize(trim, squish) validate(optional=[string, max_len=80])"

    field :note, :string,
      derives: "sanitize(trim, squish) validate(optional=[string, max_len=120])"
  end

  actions do
    for {name, master?} <- [on_the_way: false, master_on_the_way: true] do
      read name do
        description "The batches that are expected, the soonest first."
        pagination offset?: true, keyset?: true, required?: false, countable: true
        filter expr(state == :expected)

        prepare build(
                  sort: [expected_on: :asc, id: :asc],
                  load: [:units, first_lines: [shelf: [:name, :look]]]
                )

        multitenancy if(master?, do: :bypass_all, else: :enforce)
        validate {TenantContext, require_master: master?}
      end
    end

    create :create do
      description "Expects a batch: its lines, the units of each variant by its id, or one variant and its units."
      primary? true
      accept @fields
      argument :lines, {:array, :map}, constraints: [max_length: 2_000]
      argument :units_of, :map
      argument :variant_id, :uuid
      argument :units, :integer, constraints: [min: 1, max: 9_999]
      argument :arrives_in, :integer, constraints: [min: 0, max: 365]
      validate {TenantContext, require_master: false}
      change Expected
      change BatchLines
    end

    create :master_create do
      description "Expects a batch for the store a master names."
      multitenancy :allow_global
      accept [:site_id | @fields]
      argument :lines, {:array, :map}, constraints: [max_length: 2_000]
      argument :units_of, :map
      argument :variant_id, :uuid
      argument :units, :integer, constraints: [min: 1, max: 9_999]
      argument :arrives_in, :integer, constraints: [min: 0, max: 365]
      validate {TenantContext, require_master: true}
      change TenantFromSite
      change Expected
      change BatchLines
    end

    for {name, master?} <- [receive: false, master_receive: true] do
      update name do
        description "Puts what the batch holds on the shelf."
        accept []
        require_atomic? false
        multitenancy if(master?, do: :bypass, else: :enforce)
        validate {TenantContext, require_master: master?}
        change filter(expr(state == :expected))
        change transition_state(:received)
        change set_attribute(:received_at, &DateTime.utc_now/0)
        change set_attribute(:group_id, &Ash.UUIDv7.generate/0)

        change {Ask,
                question: Events.stock_before_move(), payload: &__MODULE__.asked/2, on: :units}

        change Receive
      end
    end

    for {name, master?} <- [undo_receive: false, master_undo_receive: true] do
      update name do
        description "Takes what was received off the shelf and expects the batch again."
        accept []
        require_atomic? false
        multitenancy if(master?, do: :bypass, else: :enforce)
        validate {TenantContext, require_master: master?}
        change filter(expr(state == :received))
        change transition_state(:expected)
        change set_attribute(:received_at, nil)
        change {Receive, undo: true}
      end
    end

    for {name, master?} <- [cancel: false, master_cancel: true] do
      update name do
        description "Says the batch does not come."
        accept []
        require_atomic? false
        multitenancy if(master?, do: :bypass, else: :enforce)
        validate {TenantContext, require_master: master?}
        change filter(expr(state == :expected))
        change transition_state(:cancelled)
      end
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "stock", "created"]
    publish_all :update, ["area", "stock", "changed"]
  end

  attributes do
    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 40
    end

    attribute :supplier, :string do
      public? true
      constraints max_length: 80
      description "Where it comes from."
    end

    attribute :note, :string, public?: true, constraints: [max_length: 120]
    attribute :expected_on, :date, allow_nil?: false, public?: true
    attribute :received_at, :utc_datetime_usec, public?: true

    attribute :state, :atom do
      allow_nil? false
      default :expected
      public? true
      constraints one_of: [:expected, :received, :cancelled]
    end

    attribute :group_id, :uuid do
      description "The moves that put it on the shelf (`MishkaCommerce.Stock.StockMove.group_id`)."
    end
  end

  relationships do
    belongs_to :location, MishkaCommerce.Stock.Location do
      attribute_public? true
      description "Where it goes. The Shop when none is named."
    end

    has_many :lines, MishkaCommerce.Stock.BatchLine, public?: true, sort: [position: :asc]

    has_many :first_lines, MishkaCommerce.Stock.BatchLine do
      sort position: :asc
      limit 6
      description "What a card of the page names."
    end
  end

  calculations do
    calculate :due_in, :integer, MishkaCommerce.Stock.Calculations.DueIn do
      description "The days until it is expected, by the calendar of its store."
    end
  end

  aggregates do
    sum :units, :lines, :quantity, default: 0, multitenancy: :bypass
    count :line_count, :lines, multitenancy: :bypass

    count :brings_back, :lines do
      multitenancy :bypass
      filter expr(shelf.live and shelf.state == :sold_out)
      description "The sold out variants it brings back."
    end

    count :waiting, [:lines, :shelf, :requests], authorize?: false, multitenancy: :bypass
  end

  identities do
    identity :one_per_store, [:id]
  end

  @doc "What the plugins are asked before a batch is put on the shelf (`MishkaCommerce.Resources.Changes.Ask`)."
  @spec asked(Ash.Changeset.t(), struct() | nil) :: {:ok, %{move: map()}}
  def asked(%{data: batch}, actor) do
    %{lines: lines} = Ash.load!(batch, :lines, tenant: batch.site_id, authorize?: false)

    {:ok,
     %{
       move: %{
         kind: :received,
         batch_id: batch.id,
         variant_ids: Enum.map(lines, & &1.variant_id),
         units: Enum.sum_by(lines, & &1.quantity),
         actor_id: actor && actor.id
       }
     }}
  end
end
