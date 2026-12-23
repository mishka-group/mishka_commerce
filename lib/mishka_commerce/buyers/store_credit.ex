# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.StoreCredit do
  @moduledoc """
  The store credit of a customer, as a ledger: each line adds or takes an amount (`MishkaCommerce.Amount`), and
  what the customer has is the sum of the lines. Lines are only ever added. One that was wrong is
  answered by another, never changed.

  ## It never goes below zero

  Every line is written while its customer is locked (`MishkaCommerce.Buyers.Changes.Posted`), against the sum
  of the lines at that moment. So of two that spend the last credit at once, one is refused. Each line keeps
  what was left after it (`balance_after`).

  ## The lines

  | `kind` | Written by | |
  |---|---|---|
  | `by_hand` | `:by_hand`, the staff | with a reason and who did it, always |
  | `refund` | `:system_refund` | once for each `refund_id` |
  | `spent` | `:system_spend` | once for each `order_id` |
  | `expired` | `:system_expire` | |
  | `moved` | a merge | taken from the one and given to the other |

  A line by hand is final: the staff gives or takes, says why, and it stands under their name.

  A buyer reads their own lines (`:my_credit`) without the staff's reason or name.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.CustomerPolicies,
      MishkaCommerce.Buyers.Fragments.OfCustomer,
      MishkaCommerce.Buyers.Fragments.CreditBook
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Changes.Posted
  alias MishkaCommerce.Buyers.{Helpers, MoveCredit}
  alias MishkaCommerce.Buyers.Signals
  alias MishkaCommerce.Buyers.Signals.CustomerMerged
  alias MishkaCommerce.Resources.Calculations.{DoneBy, StoreTime}

  @needed dgettext_noop("errors", "is required")
  @staff_only [:reason, :source, :actor_id, :done_by, :refund_id]
  @given [min: "0.0001", max: Amount.most()]

  postgres do
    table "mishka_commerce_store_credits"

    identity_wheres_to_sql one_spend_an_order: "kind = 'spent'"

    check_constraints do
      check_constraint :balance_after, "store_credit_not_below_zero",
        check: "(balance_after).amount >= 0",
        message: "cannot be below zero"

      check_constraint :balance_after, "store_credit_one_currency",
        check: "(balance_after).currency_code = (amount).currency_code",
        message: "is in another currency than the amount"
    end

    references do
      reference :actor, on_delete: :nilify
    end

    custom_indexes do
      index [:customer_id, :inserted_at]
    end
  end

  guardedstruct do
    auto_wire true
    field :reason, :string, derives: "sanitize(trim, squish)"
  end

  actions do
    read :of_customer do
      description "The lines of one customer, the newest first."
      argument :customer_id, :uuid, allow_nil?: false
      filter expr(customer_id == ^arg(:customer_id))
      prepare build(sort: [inserted_at: :desc, id: :desc], load: [:done_by])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :my_credit do
      description "The signed-in buyer's own lines, the newest first."
      prepare build(sort: [inserted_at: :desc, id: :desc])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :by_hand do
      description "Gives credit or takes it away, with the reason. Final."
      primary? true
      accept [:customer_id, :reason, :source]
      argument :way, :atom, default: :add, constraints: [one_of: [:add, :take]]

      argument :amount, Amount do
        description "How much, always more than nothing: `way` says the direction."
        constraints @given
      end

      validate {TenantContext, require_master: false}
      validate present(:amount), message: @needed

      validate present(:reason), message: @needed

      validate present(:source),
        message: dgettext_noop("errors", "is needed: say where it comes from"),
        where: argument_equals(:way, :add)

      change set_attribute(:kind, :by_hand)
      change set_attribute(:source, nil), where: argument_equals(:way, :take)
      change relate_actor(:actor)
      change Posted
      emit Signals, :credit_posted, fields: [:customer_id, credit_id: :id]
    end

    create :system_refund do
      description "Keeps a refund as store credit, once for each refund."
      accept [:customer_id, :order_id, :refund_id]
      argument :amount, Amount, allow_nil?: false, constraints: @given
      validate present(:refund_id)
      change set_attribute(:kind, :refund)
      change Posted
      emit Signals, :credit_posted, fields: [:customer_id, credit_id: :id]
    end

    create :system_spend do
      description "Pays an order with store credit, once for each order."
      accept [:customer_id, :order_id]
      argument :amount, Amount, allow_nil?: false, constraints: @given
      validate present(:order_id)
      change set_attribute(:kind, :spent)
      change {Posted, way: :take}
    end

    create :system_expire do
      description "Takes away credit whose time is over."
      accept [:customer_id]
      argument :amount, Amount, allow_nil?: false, constraints: @given
      change set_attribute(:kind, :expired)
      change {Posted, way: :take}
    end

    create :system_moved do
      description "One of the two lines a merge writes."
      accept [:customer_id]
      argument :amount, Amount, allow_nil?: false, constraints: @given
      argument :way, :atom, allow_nil?: false, constraints: [one_of: [:add, :take]]
      change set_attribute(:kind, :moved)
      change {Posted, merging: true}
    end

    action :system_follow_merge do
      description "Moves what the merged customer has, as a line on each side."
      argument :signal, CustomerMerged, allow_nil?: false
      run MoveCredit
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "customers", "changed"], transform: &Helpers.of_customer/1
  end

  policies do
    policy action(:my_credit) do
      forbid_unless actor_present()
      authorize_if expr(customer.user_id == ^actor(:id))
    end

    policy action([
             :system_refund,
             :system_spend,
             :system_expire,
             :system_moved,
             :system_follow_merge
           ]) do
      forbid_if always()
    end
  end

  field_policies do
    private_fields :include

    field_policy @staff_only do
      authorize_if {AccessPermissions,
                    permissions: [
                      "admin:dashboard:commerce:customer",
                      "admin:api:commerce:customer"
                    ]}
    end

    field_policy :* do
      authorize_if always()
    end
  end

  attributes do
    attribute :amount, Amount do
      allow_nil? false
      writable? false
      public? true
      description "What the line adds, or takes when it is below zero."
    end

    attribute :kind, :atom do
      allow_nil? false
      writable? false
      public? true
      constraints one_of: [:by_hand, :refund, :spent, :expired, :moved]
    end

    attribute :source, :atom do
      public? true
      filterable? false
      sortable? false
      constraints one_of: [:refund, :gesture, :gift]
      description "Where credit given by hand comes from."
    end

    attribute :reason, :string do
      public? true
      sensitive? true
      filterable? false
      sortable? false
      constraints max_length: 120
    end

    attribute :order_id, :uuid, public?: true
    attribute :refund_id, :uuid, public?: true, filterable?: false, sortable?: false

    attribute :balance_after, Amount do
      allow_nil? false
      writable? false
      public? true
      constraints min: 0
    end
  end

  relationships do
    belongs_to :actor, User do
      domain MishkaCmsCore.Accounts
    end
  end

  signals_in do
    from MishkaCommerce.Buyers.Signals do
      on :customer_merged, :system_follow_merge
    end
  end

  calculations do
    calculate :worth, :decimal, expr(amount[:amount]) do
      description "The amount as a number, for a sum: the lines may be of two currencies, and what is left is of the last."
    end

    calculate :currency, :string, expr(amount[:currency])

    calculate :done_by, :term, {DoneBy, of: :actor_id} do
      description "Who of the staff did it, as far as the reader may know. Nobody for a buyer's own act and the system's."
    end

    calculate :store_time, :term, {StoreTime, of: :inserted_at} do
      description "When it was written, on the clock of the store."
    end
  end

  identities do
    identity :one_spend_an_order, [:order_id] do
      where expr(kind == :spent)
      message dgettext_noop("errors", "has its store credit taken already")
    end

    identity :one_a_refund, [:refund_id] do
      message dgettext_noop("errors", "is kept as store credit already")
    end
  end
end
