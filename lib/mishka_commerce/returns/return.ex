# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Return do
  @moduledoc """
  Something a buyer sends back: which pieces of an order, why, how it comes back and what the buyer gets for it.

  ## Its way

  ```text
  asked ──► approved ──► received ──► settling ──► settled
    │          (a way on which nothing travels goes from asked to received)
    └──► declined
  ```

  | Action | Who | Does |
  |---|---|---|
  | `:ask` | a person | writes down what a buyer asks for, also after the days of the rules |
  | `:system_ask` | the buyer, on the page of their order | the same inside the rules (`MishkaCommerce.Returns.Rules`) |
  | `:choose` | a person | another way back, or something else for the buyer |
  | `:approve`, `:take_back_approval` | a person | says yes, and Undo of that |
  | `:decline` | a person | says no, with a reason the buyer reads. Final |
  | `:receive`, `:not_received` | a person | it came back, and Undo of that |
  | `:settle` | a person who may refund | gives the money, the credit or another one (`MishkaCommerce.Returns.Settling`) |
  | `:take_back_another` | a person who may refund | cancels the order that sends another one, while it did not leave |

  Every one of them holds the order first and reads the return again, so of two who press at once one does it.

  `settling` is the short time in which the money is on its way. A server that stops there finds the return again and goes on with
  the same plan (`MishkaCommerce.Returns.Plan`).

  `words` is what the buyer wrote. It is told to no plugin and is in no log.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshStateMachine, AshOban, GuardedStruct.AshResource],
    notifiers: [Ash.Notifier.PubSub],
    fragments: [
      MishkaCommerce.Resources.Fragments.ReturnPolicies,
      MishkaCommerce.Orders.Fragments.OfOrder,
      MishkaCommerce.Returns.Fragments.ReturnMoves,
      MishkaCommerce.Returns.Fragments.ReturnTable
    ]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.{Customer, Helpers}
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Resources.Calculations.DoneBy
  alias MishkaCommerce.Returns.Calculations.AboutOrder
  alias MishkaCommerce.Returns.{CreditNote, ReturnLine}

  @states [:asked, :approved, :declined, :received, :settling, :settled]
  @wants [:money, :another, :credit]

  postgres do
    table "mishka_commerce_returns"

    references do
      reference :customer, on_delete: :nilify
      reference :replacement, on_delete: :nilify
      reference :settled_by, on_delete: :nilify
    end

    custom_indexes do
      index [:order_id, :asked_at]
      index [:site_id, :state, :asked_at], where: "NOT test"
      index [:customer_id], where: "customer_id IS NOT NULL"

      index [:settling_at],
        name: "mishka_commerce_returns_settling_index",
        where: "state = 'settling'",
        all_tenants?: true
    end
  end

  state_machine do
    initial_states [:asked]
    default_initial_state :asked

    transitions do
      transition :approve, from: :asked, to: [:approved, :received]
      transition :system_approve, from: :asked, to: [:approved, :received]
      transition :take_back_approval, from: [:approved, :received], to: :asked
      transition :decline, from: :asked, to: :declined
      transition :receive, from: :approved, to: :received
      transition :not_received, from: :received, to: :approved
      transition :system_plan, from: :received, to: :settling
      transition :system_unplan, from: [:settling, :settled], to: :received
      transition :system_settled, from: :settling, to: :settled
    end
  end

  guardedstruct do
    auto_wire true
    field :words, :string, derives: "sanitize(trim)"
    field :decline_reason, :string, derives: "sanitize(trim, squish)"
    field :plan, :map, struct: MishkaCommerce.Returns.Plan
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["return", [nil, :site_id], "created"], transform: &Helpers.only_ids/1
    publish_all :create, ["area", "returns", "created"], transform: &Helpers.only_ids/1
    publish_all :update, ["return", [nil, :site_id], "updated"], transform: &Helpers.only_ids/1
    publish_all :update, ["area", "returns", "changed"], transform: &Helpers.only_ids/1
  end

  attributes do
    attribute :test, :boolean, allow_nil?: false, default: false, public?: true

    attribute :reason, :string do
      allow_nil? false
      public? true
      constraints max_length: 80
      description "The key of a `MishkaCommerce.Returns.Reasons`."
    end

    attribute :reason_label, :string do
      allow_nil? false
      public? true
      constraints max_length: 60
      description "What the reason was called when it was picked."
    end

    attribute :faulty, :boolean do
      allow_nil? false
      default false
      public? true

      description "Whether the thing was broken or wrong: it is written off, and the store pays the postage."
    end

    attribute :words, :string do
      public? true
      sensitive? true
      sortable? false
      constraints max_length: 1000
      description "What the buyer wrote."
    end

    for {name, about} <- [wants: "What the buyer gets.", asked_wants: "What the buyer asked for."] do
      attribute name, :atom do
        allow_nil? false
        public? true
        constraints one_of: @wants
        description about
      end
    end

    for {name, about} <- [
          way_back: "The key of a `MishkaCommerce.Plugin.ReturnWay`.",
          asked_way: "The way the buyer picked."
        ] do
      attribute name, :string do
        allow_nil? false
        public? true
        constraints max_length: 80
        description about
      end
    end

    attribute :asked_by, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:buyer, :person]
    end

    attribute :day, :integer do
      public? true

      description "How many whole days after the delivery it was asked for. None when nobody knows when it arrived."
    end

    attribute :days, :integer do
      allow_nil? false
      default 0
      public? true
      description "How many days the rules gave by then."
    end

    attribute :postage, Amount do
      public? true
      constraints min: 0
      description "What the way back costs the buyer. It is taken off what they get."
    end

    attribute :delivery_back, Amount do
      allow_nil? false
      public? true
      constraints min: 0
      description "What of the first parcel's postage goes back too."
    end

    attribute :items, Amount do
      allow_nil? false
      public? true
      constraints min: 0
      description "What the pieces cost the buyer, with their tax."
    end

    attribute :given, Amount do
      public? true
      constraints min: 0

      description "What the buyer got back in the end. None while it is not settled, or when another one was sent."
    end

    attribute :plan, :map, description: "How the money is given (`MishkaCommerce.Returns.Plan`)."

    attribute :label_url, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 500, match: ~r/\Ahttps:\/\/[^\s]+\z/
      description "Where the buyer prints the label, when the store has one."
    end

    attribute :decline_reason, :string do
      public? true
      sortable? false
      constraints max_length: 300
    end

    attribute :trouble, :string do
      public? true
      filterable? false
      sortable? false
      constraints max_length: 300
      description "Why the money did not go, in the words of the provider."
    end

    attribute :asked_at, :utc_datetime_usec,
      allow_nil?: false,
      default: &DateTime.utc_now/0,
      public?: true

    for name <- [:approved_at, :declined_at, :received_at, :settling_at, :settled_at],
        do: attribute(name, :utc_datetime_usec, public?: true)

    attribute :restocked, :boolean do
      public? true
      description "Whether the pieces are for sale again. None before they came back."
    end

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    belongs_to :customer, Customer, attribute_public?: true

    belongs_to :replacement, Order do
      attribute_public? true
      description "The order that sends another one."
    end

    belongs_to :settled_by, MishkaCmsCore.Accounts.User do
      domain MishkaCmsCore.Accounts
      attribute_public? true
    end

    has_many :lines, ReturnLine, sort: [position: :asc], public?: true
    has_many :credit_notes, CreditNote, sort: [inserted_at: :asc], public?: true
  end

  calculations do
    calculate :worth, :decimal, expr(items[:amount]) do
      public? true
      description "What came back is worth, as a number to sort by."
    end

    calculate :late, :boolean, expr(is_nil(day) or day > days) do
      public? true
      description "Whether it was asked for after the days of the rules."
    end

    calculate :about_order, :map, AboutOrder do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      description "The number of its order, and the name and the town of the buyer."
    end

    calculate :found_by, :boolean do
      description "Whether `text` is in the number of the order, in the name or the email of its buyer, or in the name or the SKU of a piece."
      argument :text, :string, allow_nil?: false, constraints: [max_length: 200]

      calculation expr(
                    fragment(
                      "EXISTS (SELECT 1 FROM mishka_commerce_orders AS o WHERE o.id = ? AND position(lower(?) in lower(concat_ws(' ', o.number, o.customer_name, o.email))) > 0)",
                      order_id,
                      ^arg(:text)
                    ) or
                      fragment(
                        "EXISTS (SELECT 1 FROM mishka_commerce_return_lines AS l WHERE l.return_id = ? AND position(lower(?) in lower(concat_ws(' ', l.name, l.sku))) > 0)",
                        id,
                        ^arg(:text)
                      )
                  )
    end

    calculate :done_by, :term, {DoneBy, of: :settled_by_id} do
      public? true
      description "Who settled it, as far as the reader may know."
    end
  end

  aggregates do
    sum :pieces, :lines, :quantity, default: 0, public?: true
  end

  identities do
    identity :one_per_store, [:id]
  end

  @doc "Where a return can be."
  @spec states() :: [atom()]
  def states, do: @states

  @doc "What a buyer can get."
  @spec wants() :: [atom()]
  def wants, do: @wants
end
