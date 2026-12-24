# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Shipment do
  @moduledoc """
  One parcel of an order: what is in it, its box and weight, the courier and the number, and how far it is. An order goes in as many
  parcels as somebody packs it in. One the buyer fetches is a parcel too (`way: :pickup`), handed over with a code.

  ## Its way

  ```text
  packed ──► on_its_way ◄──► out ──► delivered ──► back
    │             └──────────┴──► lost, back
    └──► opened                     pickup: packed ──► delivered
  ```

  | Action | Who | Does |
  |---|---|---|
  | `:pack` | a person | puts pieces nobody packed yet in a box |
  | `:open` | a person | opens it again before it left: its pieces wait to be packed |
  | `:hand_over` | a person | the courier has it. The pieces leave the shelf |
  | `:take_back` | a person | Undo of that, while the courier said nothing |
  | `:give` | a person | the buyer fetched it, and said the code |
  | `:arrive`, `:not_arrived` | a person | the buyer has it, though no courier said so, and Undo |
  | `:lose`, `:come_back` | a person | it is lost, or it came back |
  | `:track`, `:weigh` | a person | the number of the courier by hand, and another box or weight |
  | `:buy_label` | a person, a job | buys the label of a courier (`MishkaCommerce.Plugin.Carrier`) |
  | `:ask_courier`, `:report` | a person | asks the courier where it is, or says what went wrong, once each |
  | `:system_hear` | the area | what the courier said (`MishkaCommerce.Delivery.Tracking`) |

  All of them need `delivery` alone. The order follows its parcels in the same transaction (`MishkaCommerce.Delivery.Follow`), and no step of an
  order writes a parcel behind its back: who moves an order to Packed packs what is left of it, through here.

  ## What it says of the buyer

  Nothing but `goes_to`, the name and the address of the label, read from the order as it is now. No price, no email and no phone. What the label cost is
  money: it needs the permission of orders.

  `code` is what the buyer says at the shop. No person of the store reads it: who hands the parcel over types what they hear.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshStateMachine, AshOban],
    notifiers: [Ash.Notifier.PubSub],
    fragments: [
      MishkaCommerce.Resources.Fragments.DeliveryPolicies,
      MishkaCommerce.Orders.Fragments.OfOrder,
      MishkaCommerce.Delivery.Fragments.ParcelMoves,
      MishkaCommerce.Delivery.Fragments.ParcelWay
    ]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Accounts.User
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Helpers
  alias MishkaCommerce.Delivery.{Box, ShipmentLine, TrackingEvent}
  alias MishkaCommerce.Delivery.Calculations.{GoesTo, OrderFact, WeightUnit}
  alias MishkaCommerce.Permissions
  alias MishkaCommerce.Resources.Calculations.DoneBy

  @states [:packed, :on_its_way, :out, :delivered, :lost, :back, :opened]
  @on_the_road [:on_its_way, :out]

  postgres do
    table "mishka_commerce_shipments"

    identity_wheres_to_sql one_number:
                             "carrier IS NOT NULL AND tracking_number IS NOT NULL AND state <> 'opened'"

    references do
      reference :box, on_delete: :nilify
      reference :packed_by, on_delete: :nilify
    end

    custom_indexes do
      index [:order_id, :part]
      index [:site_id, :state, :packed_at], where: "NOT test"
      index [:site_id, :handed_at], where: "handed_at IS NOT NULL AND NOT test"

      index [:quiet_from],
        name: "mishka_commerce_shipments_quiet_index",
        where: "quiet_at IS NULL AND state IN ('on_its_way', 'out')",
        all_tenants?: true

      index [:look_at],
        name: "mishka_commerce_shipments_look_index",
        where: "look_at IS NOT NULL",
        all_tenants?: true
    end

    check_constraints do
      check_constraint :weight_grams, "shipment_weight_above_zero",
        check: "weight_grams IS NULL OR weight_grams > 0",
        message: "is more than nothing"
    end
  end

  state_machine do
    initial_states [:packed]
    default_initial_state :packed

    transitions do
      transition :open, from: :packed, to: :opened
      transition :system_open, from: :packed, to: :opened
      transition :hand_over, from: :packed, to: :on_its_way
      transition :take_back, from: :on_its_way, to: :packed
      transition :give, from: :packed, to: :delivered
      transition :arrive, from: [:on_its_way, :out, :lost], to: :delivered
      transition :not_arrived, from: :delivered, to: [:on_its_way, :packed]
      transition :lose, from: @on_the_road, to: :lost
      transition :come_back, from: [:on_its_way, :out, :lost, :delivered], to: :back

      transition :system_hear,
        from: [:packed, :on_its_way, :out, :lost, :delivered, :back],
        to: [:packed, :on_its_way, :out, :lost, :delivered, :back]
    end
  end

  field_policies do
    field_policy :label_cost do
      authorize_if {AccessPermissions, permissions: Permissions.names(:order)}
    end

    field_policy :* do
      authorize_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["shipment", [nil, :site_id], "created"], transform: &Helpers.only_ids/1
    publish_all :create, ["area", "shipments", "created"], transform: &Helpers.only_ids/1
    publish_all :update, ["shipment", [nil, :site_id], "updated"], transform: &Helpers.only_ids/1
    publish_all :update, ["area", "shipments", "changed"], transform: &Helpers.only_ids/1
  end

  attributes do
    attribute :part, :integer do
      allow_nil? false
      public? true
      constraints min: 1
      description "Which parcel of its order it is, counted from one. A number is not used again."
    end

    attribute :way, :atom do
      allow_nil? false
      default :sent
      public? true
      constraints one_of: [:sent, :pickup]
    end

    attribute :test, :boolean do
      allow_nil? false
      default false
      public? true
      description "Of a test order: it takes nothing off the shelf and buys no label."
    end

    attribute :box_name, :string, public?: true, constraints: [max_length: 60]

    attribute :weight_grams, :integer do
      public? true
      constraints max: 1_000_000
      description "With its box. None while nobody knows it."
    end

    attribute :carrier, :string do
      public? true
      constraints max_length: 80

      description "The key of its courier (`MishkaCommerce.Plugin.Carrier`). None for one a person wrote by name."
    end

    attribute :carrier_name, :string, public?: true, constraints: [max_length: 80]
    attribute :service, :string, public?: true, constraints: [max_length: 80]

    attribute :tracking_number, :string do
      public? true
      sensitive? true
      constraints max_length: 80
    end

    attribute :tracking_url, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 500, match: ~r/\Ahttps:\/\/[^\s]+\z/
      description "The courier's own page of it, for the buyer."
    end

    attribute :label_ref, :string do
      constraints max_length: 200
      description "What the courier calls the label, to print it again."
    end

    attribute :label_cost, Amount do
      public? true
      filterable? false
      sortable? false
      description "What the store paid the courier."
    end

    attribute :labelled_at, :utc_datetime_usec, public?: true

    attribute :label_wanted_at, :utc_datetime_usec,
      public?: true,
      description: "When somebody asked for a label that a job is to buy."

    attribute :label_trouble, :string do
      public? true
      filterable? false
      sortable? false
      constraints max_length: 300
      description "Why the label was not bought, in the courier's words."
    end

    attribute :packed_at, :utc_datetime_usec do
      allow_nil? false
      default &DateTime.utc_now/0
      public? true
    end

    for {name, about} <- [
          handed_at: "When the courier got it.",
          delivered_at: "When the buyer had it.",
          expected_at: "When the courier means to be there.",
          seen_at: "The last time the courier or a person said something of it.",
          quiet_from:
            "From when on it is slow: nothing was heard of it for too long. None once it is over.",
          quiet_at: "When the store was told that it is slow.",
          look_at: "When its courier is asked again.",
          traced_at: "When a person asked the courier where it is.",
          reported_at: "When a person told the courier what went wrong."
        ] do
      attribute name, :utc_datetime_usec, public?: true, description: about
    end

    attribute :reported, :string do
      public? true
      filterable? false
      sortable? false
      constraints max_length: 300
      description "What went wrong, in the words of the person."
    end

    attribute :off_the_shelf, :boolean do
      allow_nil? false
      default false
      public? true

      description "Whether its pieces left the shelf. False for one on the road when the shelf had fewer, until somebody counts it."
    end

    attribute :code, :string do
      sensitive? true
      constraints max_length: 12
      description "What the buyer says to fetch it."
    end

    attribute :resent_order_id, :uuid,
      public?: true,
      description: "The order that sends the same pieces again, for a parcel that never arrived."

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    belongs_to :box, Box, attribute_public?: true

    belongs_to :packed_by, User do
      domain MishkaCmsCore.Accounts
      attribute_public? true
    end

    has_many :lines, ShipmentLine, sort: [position: :asc], public?: true
    has_many :scans, TrackingEvent, sort: [at: :desc, id: :desc], public?: true
  end

  calculations do
    calculate :quiet,
              :boolean,
              expr(state in ^@on_the_road and not is_nil(quiet_from) and quiet_from <= now()) do
      public? true
      description "Whether it is on the road and nothing was heard of it for too long."
    end

    calculate :moves, :atom, expr(if(quiet, do: :quiet, else: state)) do
      public? true
      constraints one_of: [:quiet | @states]
      description "Its state, or `:quiet` for one that is slow."
    end

    calculate :number, :string, {OrderFact, of: :number} do
      public? true
      description "The number of its order."
    end

    calculate :paid_at, :utc_datetime_usec, {OrderFact, of: :paid_at} do
      public? true
      description "When its order was paid."
    end

    calculate :slip_lines, {:array, :string}, {OrderFact, of: :slip_lines} do
      public? true
      filterable? false
      sortable? false
      description "What a rule has printed on its slip."
    end

    calculate :order_state, :atom, {OrderFact, of: :state} do
      public? true
      constraints one_of: [:open, :on_hold, :done, :ended]
    end

    calculate :order_money, :atom, {OrderFact, of: :payment_state} do
      public? true

      description "How the money of its order stands, in a word and with no amount: who packs has to know when all of it went back."
    end

    calculate :goes_to, :map, GoesTo do
      public? true
      sensitive? true
      description "The name and the address of its label, as the order has them now."
    end

    calculate :weight_unit, :atom, WeightUnit, public?: true

    calculate :done_by, :term, {DoneBy, of: :packed_by_id} do
      public? true
      description "Who packed it, as far as the reader may know."
    end
  end

  aggregates do
    sum :pieces, :lines, :quantity, default: 0, public?: true

    count :parts, [:order, :parcels] do
      public? true
      filter expr(state != :opened)
      description "In how many parcels its order goes."
    end

    count :place, [:order, :parcels] do
      public? true
      filter expr(state != :opened and part <= parent(part))
      description "Which of these it is, for a buyer: an opened one is not counted."
    end
  end

  identities do
    identity :one_per_store, [:id]
    identity :a_part_once, [:order_id, :part]

    identity :one_number, [:carrier, :tracking_number] do
      where expr(not is_nil(carrier) and not is_nil(tracking_number) and state != :opened)
    end
  end

  @doc "Where a parcel can be."
  @spec states() :: [atom()]
  def states, do: @states

  @doc "Where a parcel is while a courier has it."
  @spec on_the_road() :: [atom()]
  def on_the_road, do: @on_the_road
end
