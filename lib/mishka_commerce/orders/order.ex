# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Order do
  @moduledoc """
  An order of a store: what was bought, for how much, by whom, how far its money is and at which step of the store's flow
  it stands.

  ## What was true stays

  Names, prices, tax, the delivery that was picked and the language are written once, from the snapshot of the
  attempt that was paid (`MishkaCommerce.Carts.Snapshot`), and its lines beside it (`MishkaCommerce.Orders.OrderLine`). No
  action changes them, and the database holds that the amounts add up.

  ## One cart, one order

  `cart_id` is unique in a store, and the order is written in one transaction with everything it takes
  (`MishkaCommerce.Orders.Placing`, ADR 0007). An order made by hand has no cart: it is given its id, and asked twice with
  one id it is one order.

  ## Three things that move, each on its own

  | Field | Says | Moved by |
  |---|---|---|
  | `step_key` | the last step of the flow the order reached | `MishkaCommerce.Orders.move/3` |
  | `payment_state`, `paid`, `refunded` | how its money stands | counted again from its payments (`MishkaCommerce.Orders.Counting`) |
  | `state` | `:open`, `:on_hold`, `:done` once the last step is reached, `:ended` when it is cancelled | the state machine |

  `stage` is the last of the five steps every store has that the order reached, whatever steps of its own the store put between
  them, so the lists of every store count by one word.

  ## A test order

  One paid with test keys has a number of its own row (`KC-T0001`), takes no stock, no discount and no credit, makes no
  customer, and is in no figure and no count: `test` is false in every read that counts.

  ## Who may

  The store's people with `admin:dashboard:commerce:order` read them. Moving one, making one by hand and cancelling one ask for a
  permission more each (`MishkaCommerce.Permissions`).

  A buyer reads their own, `:my_orders` and `:my_order`: those where the shop knew it was them (`named`), without what the staff
  wrote. Every `system_` action is run by the area itself. The rows hold a buyer's data, so they join no event log (ADR 0012): the
  history is `MishkaCommerce.Orders.OrderEvent`.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    notifiers: [Ash.Notifier.PubSub, MishkaCommerce.Orders.Notifiers.CountToShip],
    extensions: [AshStateMachine, AshOban, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Orders.Fragments.LetsGo,
      MishkaCommerce.Resources.Fragments.OrderPolicies,
      MishkaCommerce.Orders.Fragments.OrderMoves,
      MishkaCommerce.Orders.Fragments.OrderTable,
      MishkaCommerce.Custom.Fragments.OnOrders
    ]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Accounts.Types.Email
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Calculations.InOtherLetters
  alias MishkaCommerce.Buyers.{Customer, Helpers}
  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Custom.Helpers.Follow
  alias MishkaCommerce.Events
  alias MishkaCommerce.Offers.Applied
  alias MishkaCommerce.Orders.Actions.MadeByHand
  alias MishkaCommerce.Orders.Calculations.StepLabel
  alias MishkaCommerce.Orders.Changes.Bought
  alias MishkaCommerce.Orders.{Facts, FlowStep, OrderEvent, OrderLine, Signals}
  alias MishkaCommerce.Permissions
  alias MishkaCommerce.Resources.Changes.Tell
  alias MishkaCommerce.Resources.Types.Language

  @names ["admin:dashboard:commerce:order", "admin:api:commerce:order"]

  @payment_states [
    :awaiting,
    :on_delivery,
    :held,
    :paid,
    :part_paid,
    :partly_refunded,
    :refunded,
    :failed
  ]

  @stages [:placed, :paid, :packed, :shipped, :delivered]
  @risks [:normal, :elevated, :highest]

  @frozen [
    :id,
    :number,
    :test,
    :channel,
    :cart_id,
    :customer_id,
    :named,
    :email,
    :customer_name,
    :language,
    :items,
    :discount,
    :delivery_price,
    :tax_total,
    :credit,
    :total,
    :paid,
    :refunded,
    :tax_included,
    :ship_to,
    :bill_to,
    :delivery,
    :tax,
    :discount_code,
    :discounts,
    :custom,
    :payment_way,
    :paid_before,
    :placed_at,
    :step_id,
    :step_key,
    :step_since,
    :unpaid_until
  ]

  @amounts [
    :items,
    :discount,
    :delivery_price,
    :tax_total,
    :credit,
    :total,
    :paid,
    :refunded
  ]

  @staff_only [
    :custom,
    :discounts,
    :disputed,
    :held_at,
    :hold_reason,
    :channel,
    :version,
    :end_reason,
    :goes_on_unpaid_at,
    :risk,
    :risk_answered_at,
    :held_for,
    :unpaid_until,
    :paid_before
  ]

  postgres do
    table "mishka_commerce_orders"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    custom_statements do
      statement :custom_fields do
        up Follow.up("mishka_commerce_orders", :order)
        down Follow.down("mishka_commerce_orders")
      end
    end

    references do
      reference :site, on_delete: :delete

      reference :customer,
        on_delete: {:nilify, [:customer_id]},
        match_with: [site_id: :site_id],
        match_type: :simple

      reference :step, on_delete: :nothing, match_with: [site_id: :site_id], match_type: :full
    end

    custom_indexes do
      index [:site_id, :placed_at]
      index [:site_id, :stage, :placed_at], where: "NOT test"
      index [:site_id, :sold_at], where: "sold_at IS NOT NULL AND NOT test"
      index [:site_id, :payment_way]

      index [:unpaid_until],
        name: "mishka_commerce_orders_overdue_index",
        where: "unpaid_until IS NOT NULL AND state = 'open' AND (paid).amount = 0",
        all_tenants?: true

      index [:site_id, :payment_state, :placed_at]
      index [:customer_id, :placed_at], where: "customer_id IS NOT NULL", all_tenants?: true

      index [:site_id, "lower(email::text)", :placed_at],
        name: "mishka_commerce_orders_email_index"

      index [:site_id, :step_key, :step_since],
        name: "mishka_commerce_orders_waiting_index",
        where: "state IN ('open', 'on_hold') AND payment_state <> 'refunded' AND NOT test"
    end

    check_constraints do
      check_constraint :total, "order_amounts_add_up",
        check:
          "(total).amount = (items).amount - (discount).amount + (delivery_price).amount - (credit).amount + (CASE WHEN tax_included THEN 0 ELSE (tax_total).amount END)",
        message: "the amounts have to add up to it"

      check_constraint :total, "order_amounts_not_below_zero",
        check: "LEAST(#{Enum.map_join(@amounts, ", ", &"(#{&1}).amount")}) >= 0",
        message: "is never below zero"

      check_constraint :total, "order_amounts_one_currency",
        check:
          Enum.map_join(
            @amounts -- [:total],
            " AND ",
            &"(#{&1}).currency_code = (total).currency_code"
          ),
        message: "every amount of an order is of one currency"
    end
  end

  field_policies do
    field_policy @staff_only do
      authorize_if {AccessPermissions, permissions: @names}
    end

    field_policy :* do
      authorize_if always()
    end
  end

  state_machine do
    initial_states [:open]
    default_initial_state :open

    transitions do
      transition :hold, from: :open, to: :on_hold
      transition :hold_for_risk, from: :open, to: :on_hold
      transition :release, from: :on_hold, to: :open
      transition :system_end_unpaid, from: :open, to: [:open, :ended]
      transition :cancel, from: [:open, :on_hold], to: :ended
      transition :move, from: [:open, :done], to: [:open, :done]
      transition :step_back, from: [:open, :done], to: :open
      transition :system_reach, from: [:open, :done], to: [:open, :done]
      transition :system_follow, from: [:open, :done], to: [:open, :done]
    end
  end

  oban do
    triggers do
      trigger :end_unpaid do
        action :system_end_unpaid
        where expr(overdue)
        queue :commerce
        scheduler_cron "*/10 * * * *"
        max_attempts 3
        read_action :system_overdue
        use_tenant_from_record? true
        worker_module_name __MODULE__.EndUnpaidWorker
        scheduler_module_name __MODULE__.EndUnpaidScheduler
      end
    end

    scheduled_actions do
      schedule :count_to_ship, "@reboot" do
        action :system_count_to_ship
        queue :commerce
        max_attempts 3
        worker_module_name MishkaCommerce.Orders.Order.CountToShipWorker
      end
    end
  end

  guardedstruct do
    auto_wire true
    field :ship_to, :map, struct: Snapshot.Place
    field :bill_to, :map, struct: Snapshot.Place
    field :delivery, :map, struct: Snapshot.Delivery
    field :tax, :map, struct: Snapshot.Tax
    field :discounts, :map, struct: Applied
  end

  actions do
    read :read do
      description "The store's orders."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :of_customer do
      description "The orders of one customer, the newest first. A test order is none."
      argument :customer_id, :uuid, allow_nil?: false
      filter expr(customer_id == ^arg(:customer_id) and not test)
      prepare build(sort: [placed_at: :desc, id: :desc])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :my_orders do
      description "The orders of the signed-in buyer, the newest first. One that somebody made with only their email is not theirs to read."
      filter expr(named and not test)
      prepare build(sort: [placed_at: :desc, id: :desc])

      pagination offset?: true,
                 keyset?: true,
                 required?: false,
                 countable: true,
                 default_limit: 20
    end

    read :my_order do
      description "One order of the signed-in buyer, by its number."
      get? true
      argument :number, :string, allow_nil?: false
      filter expr(named and number == ^arg(:number))
    end

    read :system_of_customer do
      description "Every order of one customer, for a merge."
      argument :customer_id, :uuid, allow_nil?: false
      filter expr(customer_id == ^arg(:customer_id))
    end

    read :system_overdue do
      description "The orders of every store whose first money never came in time."
      multitenancy :bypass_all
      filter expr(overdue)
      pagination keyset?: true, required?: false
    end

    create :system_place do
      description "Writes the order as it was bought (`MishkaCommerce.Orders.Placing`)."
      accept @frozen
      argument :lines, {:array, :map}, allow_nil?: false, constraints: [min_length: 1]
      argument :no_discount, :string
      change Bought

      emit Signals, :order_placed,
        fields: [
          :customer_id,
          :test,
          :total,
          order_id: :id,
          at: :placed_at
        ],
        description: "With its lines written."

      change {Tell, notice: Events.order_placed(), payload: &Facts.placed/1}
    end

    action :system_count_to_ship do
      description "Puts every store's number of orders to ship beside the menu entry, once a node starts."

      run fn _input, _context ->
        MishkaCommerce.Orders.Notifiers.CountToShip.count_all()
        :ok
      end
    end

    action :place_by_hand, :struct do
      description "An order a person of the store makes (`MishkaCommerce.Orders.Placing.by_hand/3`)."
      constraints instance_of: __MODULE__
      argument :id, :uuid, allow_nil?: false
      argument :snapshot, :struct, allow_nil?: false, constraints: [instance_of: Snapshot]
      argument :way, :string

      argument :paid_before, :boolean,
        default: false,
        description: "The person has its money already."

      run MadeByHand
    end

    update :system_respell do
      description "Writes the email as it is kept now, for an order from before (`MishkaCommerce.Buyers.Spellings`)."
      accept [:email]
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action(:place_by_hand) do
      authorize_if {AccessPermissions, permissions: Permissions.names(:order_place)}
    end

    policy action([:my_orders, :my_order]) do
      forbid_unless actor_present()
      authorize_if expr(customer.user_id == ^actor(:id))
    end

    policy action([
             :system_of_customer,
             :system_overdue,
             :system_place,
             :system_count_to_ship,
             :system_respell
           ]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["order", [nil, :site_id], "created"], transform: &Helpers.only_ids/1
    publish_all :create, ["area", "orders", "created"], transform: &Helpers.only_ids/1
    publish_all :update, ["order", [nil, :site_id], "updated"], transform: &Helpers.only_ids/1
    publish_all :update, ["area", "orders", "changed"], transform: &Helpers.only_ids/1
  end

  attributes do
    uuid_v7_primary_key :id, writable?: true

    attribute :number, :string do
      allow_nil? false
      public? true
      constraints max_length: 24
      description "What people call it: `KC-10482`. Per store, in order, never used again."
    end

    attribute :test, :boolean, allow_nil?: false, default: false, public?: true

    attribute :channel, :atom do
      allow_nil? false
      default :checkout
      public? true
      filterable? false
      sortable? false
      constraints one_of: [:checkout, :admin]
      description "Who made it: a buyer at the checkout, or a person of the store."
    end

    attribute :cart_id, :uuid, description: "The cart it was. None for an order made by hand."

    attribute :named, :boolean do
      allow_nil? false
      default false
      public? true

      description "Whether the shop knew its customer: the account that was signed in, or the one a person of the store picked. False when somebody only typed the email."
    end

    attribute :email, Email do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 320
    end

    attribute :customer_name, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 200
    end

    attribute :language, Language, public?: true

    for {name, about} <- [
          items: "Every line before its discount.",
          discount: "What came off the lines.",
          delivery_price: "What the delivery costs the buyer.",
          tax_total: "The tax, inside the prices when `tax_included`.",
          credit: "What store credit paid.",
          total: "What the buyer pays in money."
        ] do
      attribute name, Amount, allow_nil?: false, public?: true, description: about
    end

    attribute :tax_included, :boolean, allow_nil?: false, default: false, public?: true

    attribute :ship_to, :map do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      description "Where it goes (`MishkaCommerce.Carts.Snapshot.Place`), as it was typed."
    end

    attribute :bill_to, :map do
      public? true
      sensitive? true
      filterable? false
      sortable? false
    end

    attribute :delivery, :map do
      public? true

      description "The way that was picked, whole, as `MishkaCommerce.Carts.Snapshot` keeps it. One for the order, however many parcels it goes in."
    end

    attribute :tax, :map, description: "Who counted the tax, and its reference there."
    attribute :discount_code, :string, public?: true, constraints: [max_length: 100]

    attribute :discounts, :map do
      public? true
      filterable? false
      sortable? false
      description "The price with its discounts, as `MishkaCommerce.Offers.Applied` said it."
    end

    attribute :custom, :map do
      allow_nil? false
      default %{}
      public? true
      sensitive? true
      filterable? false
      sortable? false

      description "What plugins of the store keep with it, names as given, and what it has in the custom fields of the store (`MishkaCommerce.Custom.Field`)."
    end

    attribute :payment_way, :string do
      public? true
      constraints max_length: 60

      description "The key of the way the buyer picked, or of the first that paid an order made by hand. None for an order that costs nothing."
    end

    attribute :paid_before, :boolean do
      allow_nil? false
      public? true
      filterable? false
      sortable? false
      default false

      description "Whether the person who made it by hand had its money already. Its buyer is then never asked for it, not even in the moment before it is marked as paid."
    end

    attribute :placed_at, :utc_datetime_usec do
      allow_nil? false
      default &DateTime.utc_now/0
      public? true
    end

    attribute :payment_state, :atom do
      allow_nil? false
      default :awaiting
      public? true
      constraints one_of: @payment_states

      description "`:on_delivery` is paid at the door or at the pickup, `:held` is on the card and not taken yet."
    end

    attribute :paid, Amount, allow_nil?: false, public?: true
    attribute :refunded, Amount, allow_nil?: false, public?: true
    attribute :paid_at, :utc_datetime_usec, public?: true

    attribute :sold_at, :utc_datetime_usec do
      public? true

      description "Since when the store has money of it, or when it was placed if it costs nothing."
    end

    attribute :units, :integer do
      allow_nil? false
      default 0
      public? true
      description "How many things are in it."
    end

    attribute :goes_on_unpaid_at, :utc_datetime_usec do
      public? true
      filterable? false
      sortable? false
      description "When a person let it go on though a part of its money is missing."
    end

    attribute :disputed, :boolean do
      allow_nil? false
      default false
      public? true
      filterable? false
      sortable? false
      description "Whether a buyer's bank asks for its money back."
    end

    attribute :risk, :atom do
      constraints one_of: @risks
      public? true
      filterable? false
      sortable? false
      description "How risky the provider finds its money. Nothing when no provider said so."
    end

    attribute :risk_answered_at, :utc_datetime_usec do
      public? true
      filterable? false
      sortable? false
      description "When a person looked at the risk and let the order go on."
    end

    attribute :tax_told_at, :utc_datetime_usec do
      description "When the service that counted the tax was told of the sale."
    end

    attribute :step_key, :string do
      allow_nil? false
      public? true
      constraints max_length: 60
      description "The last step it reached (`MishkaCommerce.Orders.FlowStep`)."
    end

    attribute :step_since, :utc_datetime_usec, allow_nil?: false, public?: true

    attribute :stage, :atom do
      allow_nil? false
      default :placed
      writable? false
      public? true
      constraints one_of: @stages
      description "The last of the core's steps it reached. The tabs and the figures count by it."
    end

    attribute :done_at, :utc_datetime_usec, public?: true

    attribute :held_at, :utc_datetime_usec, public?: true, filterable?: false, sortable?: false

    attribute :pack_first, :boolean do
      allow_nil? false
      default false
      public? true

      description "Whether it stands before the others in the list to pack, as a rule said (`MishkaCommerce.Custom.Rule`)."
    end

    attribute :slip_lines, {:array, :string} do
      allow_nil? false
      default []
      public? true
      filterable? false
      sortable? false
      description "What a rule has printed on the packing slip, under the items."
    end

    attribute :hold_reason, :string do
      public? true
      filterable? false
      sortable? false
      constraints max_length: 200
      description "Why it waits, for the store's people alone."
    end

    attribute :held_for, :atom do
      public? true
      filterable? false
      sortable? false
      constraints one_of: [:person, :risk]

      description "Who holds it: a person, whose words are `hold_reason`, or the risk of its payment."
    end

    attribute :unpaid_until, :utc_datetime_usec do
      public? true
      filterable? false
      sortable? false

      description "Till when the store waits for its first money (`MishkaCommerce.Orders.Unpaid`). None for one that waits for ever."
    end

    attribute :ended_at, :utc_datetime_usec, public?: true

    attribute :end_reason, :string do
      public? true
      filterable? false
      sortable? false
      constraints max_length: 200
    end

    attribute :version, :integer do
      allow_nil? false
      default 1
      writable? false
      public? true
      filterable? false
      sortable? false
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :customer, Customer do
      description "Whose it is. None for a test order, and for one with no email."
    end

    belongs_to :step, FlowStep do
      allow_nil? false
      description "The row of `step_key`, so the database keeps a step an order stands on."
    end

    has_many :lines, OrderLine, sort: [position: :asc]
    has_many :events, OrderEvent, sort: [at: :desc, id: :desc]

    has_many :parcels, MishkaCommerce.Delivery.Shipment do
      sort part: :asc

      description "What it is sent in (`MishkaCommerce.Delivery.Shipment`), read with the permission of the delivery."
    end
  end

  calculations do
    calculate :in_other_letters, :boolean, InOtherLetters do
      description "Whether its email has letters beside a to z."
    end

    calculate :step_label, :string, StepLabel do
      public? true

      description "What the store calls the step it stands on, for everybody who may read the order."
    end

    calculate :currency, :string, expr(total[:currency]) do
      public? true
      description "The currency of every amount it has."
    end

    calculate :missing,
              Amount,
              expr(if paid[:amount] >= total[:amount], do: total + -total, else: total + -paid) do
      public? true
      description "What of its total never came."
    end

    calculate :worth, :decimal, expr(paid[:amount] - refunded[:amount]) do
      description "What the store has of its money, as a number a sum is made of. Its `currency` says of what."
    end

    calculate :found_by, :boolean do
      description "Whether `text` is in its number, its buyer's name, email or city, or in the name or the SKU of a line."
      argument :text, :string, allow_nil?: false, constraints: [max_length: 200]

      calculation expr(
                    contains(string_downcase(number), string_downcase(^arg(:text))) or
                      contains(string_downcase(customer_name), string_downcase(^arg(:text))) or
                      contains(email, string_downcase(^arg(:text))) or
                      contains(
                        string_downcase(fragment("(? ->> 'city')", ship_to)),
                        string_downcase(^arg(:text))
                      ) or
                      exists(
                        lines,
                        contains(string_downcase(name), string_downcase(^arg(:text))) or
                          contains(string_downcase(sku), string_downcase(^arg(:text)))
                      )
                  )
    end

    calculate :troubled,
              :boolean,
              expr((payment_state == :failed and state != :ended) or disputed) do
      description "Whether its payment failed or a buyer's bank asks for it back."
    end

    calculate :in_dispute, :boolean, expr(disputed) do
      description "Whether a buyer's bank asks for its money back, for a count."
    end

    calculate :worrying,
              :boolean,
              expr(risk in [:elevated, :highest] and is_nil(risk_answered_at) and state != :ended) do
      description "Whether somebody has to look at the risk of its payment."
    end

    calculate :overdue,
              :boolean,
              expr(
                not is_nil(unpaid_until) and unpaid_until <= now() and state == :open and
                  paid[:amount] == 0 and
                  (payment_state in [:awaiting, :failed] or
                     (payment_state == :on_delivery and payment_way == "offline:pay_at_pickup" and
                        stage in [:placed, :paid]))
              ) do
      description "Whether its first money should have come by now."
    end
  end

  identities do
    identity :one_per_store, [:id]
    identity :number, [:number]
    identity :cart, [:cart_id]
  end

  @doc "How the money of an order can stand."
  @spec payment_states() :: [atom()]
  def payment_states, do: @payment_states
end
