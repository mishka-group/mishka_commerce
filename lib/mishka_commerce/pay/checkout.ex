# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Checkout do
  @moduledoc """
  One attempt of a buyer to pay a cart, written before the provider is asked: which store, which cart as it was
  (`cart_version`), which way, with which set of keys, how much and in which currency. A payment settles an order
  only against this row (`MishkaCommerce.Pay.settle/3`), never against what a caller says.

  Its `id` is the reference the provider keeps and gives back on the payment, so a payment names the one attempt it
  is for. The terms are written once; no action changes them.

  | `state` | means |
  |---|---|
  | `:opening` | written, and the provider has not answered yet |
  | `:open` | the buyer can pay |
  | `:waiting` | an order was placed on it, and a person of the store marks the money received |
  | `:held` | an order was placed on it, and the money is held on the card, not taken |
  | `:settled` | its money was taken, for the one order in `order_id` |
  | `:superseded` | the cart changed or a newer attempt was made. Paying it settles nothing by itself |
  | `:closed` | it ended with no payment |

  It keeps its own `snapshot` of what was being bought, so the order of an attempt is always the one the buyer paid
  for, whatever the cart became. An attempt with `for_order_id` pays an order there already is, for what is still owed
  on it (`MishkaCommerce.Pay.checkout_order/3`). A cart has one order, and the database holds that.

  When that order is cancelled, every attempt of its cart says so (`ended_order_id`): none of them is paid any more, and
  what still arrives on one goes back (`MishkaCommerce.Pay.order_ended/2`).

  Only `MishkaCommerce.Pay.Moves` changes a state. Every write is the system's, and is announced on the `payments`
  topic. A job (`:tend`) ends at the provider what must not be paid any more and looks at the open ones no message
  came for.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshOban],
    fragments: [MishkaCommerce.Resources.Fragments.PaymentPolicies]

  @terms [:cart_id, :cart_version, :attempt, :way, :provider, :key_set, :total_minor] ++
           [:currency, :by_hand, :hold, :snapshot, :for_order_id]

  postgres do
    table "mishka_commerce_pay_checkouts"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    identity_wheres_to_sql one_payable: "state IN ('opening', 'open')",
                           one_cart_per_order: "for_order_id IS NULL",
                           one_order_per_cart: "order_id IS NOT NULL AND for_order_id IS NULL"

    references do
      reference :site, on_delete: :delete
    end

    custom_indexes do
      index [:site_id, :order_id]
    end

    check_constraints do
      check_constraint :total_minor, "pay_checkout_total",
        check: "total_minor >= 0",
        message: "is less than nothing"

      check_constraint :order_id, "pay_checkout_has_its_order",
        check: "state NOT IN ('waiting', 'held', 'settled') OR order_id IS NOT NULL",
        message: "is needed once the money has an order"
    end
  end

  oban do
    triggers do
      trigger :tend do
        action :tend

        where expr(
                fragment("cardinality(?) > 0", to_close) or
                  (is_nil(ended_at) and not is_nil(checkout_id) and by_hand == false and
                     inserted_at < ago(15, :minute) and
                     ((inserted_at > ago(3, :day) and
                         (is_nil(looked_at) or looked_at < ago(15, :minute))) or
                        (state == :held and (is_nil(looked_at) or looked_at < ago(6, :hour)))))
              )

        queue :commerce_pay
        scheduler_cron "*/5 * * * *"
        max_attempts 1
        lock_for_update? false
        read_action :to_tend
        use_tenant_from_record? true
        worker_module_name __MODULE__.TendWorker
        scheduler_module_name __MODULE__.TendScheduler
      end
    end
  end

  actions do
    read :read do
      description "What the store's buyers were asked to pay."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :to_tend do
      description "The attempts of every store, for the job."
      multitenancy :allow_global
      pagination keyset?: true, required?: false
    end

    create :system_write do
      description "Writes the terms of an attempt."
      accept @terms
    end

    update :system_move do
      description "Changes the state, where `MishkaCommerce.Pay.Moves` allows it."
      accept [:state, :checkout_id, :payment_id, :order_id]
    end

    update :system_order_ended do
      description "Its order was cancelled, so no money on it is for an order any more."
      accept [:ended_order_id]
    end

    update :system_to_close do
      description "Notes a page of the provider that must not be paid any more."
      argument :page, :string, allow_nil?: false

      change atomic_update(
               :to_close,
               expr(
                 fragment(
                   "array_append(array_remove(?, ?), ?)",
                   to_close,
                   ^arg(:page),
                   ^arg(:page)
                 )
               ),
               cast_atomic?: false
             )
    end

    update :system_closed do
      description "The provider ended the page, or cannot."
      argument :page, :string, allow_nil?: false

      change atomic_update(
               :to_close,
               expr(fragment("array_remove(?, ?)", to_close, ^arg(:page))),
               cast_atomic?: false
             )
    end

    update :system_looked do
      description "It was read at the provider."
      accept [:ended_at]
      change atomic_update(:looked_at, expr(now()))
    end

    update :tend do
      description "Ends at the provider what must not be paid any more, and looks at one no message came for."
      accept []
      require_atomic? false
      transaction? false
      change MishkaCommerce.Pay.Changes.TendCheckout
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action([
             :to_tend,
             :system_write,
             :system_move,
             :system_order_ended,
             :system_to_close
           ]) do
      forbid_if always()
    end

    policy action([:system_closed, :system_looked, :tend]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "payments", "changed"]
    publish :system_move, ["area", "payments", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :cart_id, :uuid, allow_nil?: false, public?: true

    attribute :cart_version, :string do
      allow_nil? false
      public? true
      constraints max_length: 100

      description "Names the cart as it was asked for: another one for every change of what it costs or holds."
    end

    attribute :attempt, :integer, allow_nil?: false, public?: true, constraints: [min: 0]

    attribute :way, :string do
      allow_nil? false
      public? true
      constraints max_length: 130
      description "The way to pay, as `MishkaCommerce.Pay.WayInfo` names it: `stripe:card`."
    end

    attribute :provider, :string, allow_nil?: false, public?: true, constraints: [max_length: 60]

    attribute :key_set, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:test, :live]
      description "The set of keys it was opened with. An order of a `:test` one is no sale."
    end

    attribute :total_minor, :integer, allow_nil?: false, public?: true, constraints: [min: 0]
    attribute :currency, :string, allow_nil?: false, public?: true, constraints: [max_length: 3]
    attribute :by_hand, :boolean, allow_nil?: false, public?: true, default: false

    attribute :hold, :boolean do
      allow_nil? false
      public? true
      default false
      description "Whether the money is only held on the card until the order ships."
    end

    attribute :state, :atom do
      allow_nil? false
      public? true
      default :opening
      constraints one_of: [:opening, :open, :waiting, :held, :settled, :superseded, :closed]
    end

    attribute :checkout_id, :string, public?: true, description: "What the provider calls it."

    attribute :snapshot, :map do
      allow_nil? false
      default %{}
      sensitive? true

      description "What was being bought (`MishkaCommerce.Carts.Snapshot`), as the cart was. The order of this attempt is written from it."
    end

    attribute :for_order_id, :uuid,
      public?: true,
      description: "The order it was opened to pay, when there was one already."

    attribute :ended_order_id, :uuid,
      public?: true,
      description: "The order of its cart, once that is cancelled."

    attribute :payment_id, :uuid, public?: true, description: "The payment that is for it."
    attribute :order_id, :uuid, public?: true, description: "The one order it pays."

    attribute :to_close, {:array, :string} do
      allow_nil? false
      default []
      description "The provider's pages that are still to be ended there."
    end

    attribute :looked_at, :utc_datetime_usec,
      description: "When it was last read at the provider."

    attribute :ended_at, :utc_datetime_usec, description: "When the provider said it is over."

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  identities do
    identity :one_per_attempt, [:site_id, :cart_id, :attempt]
    identity :one_payable, [:site_id, :cart_id], where: expr(state in [:opening, :open])
    identity :one_per_payment, [:payment_id]
    identity :one_cart_per_order, [:order_id], where: expr(is_nil(for_order_id))

    identity :one_order_per_cart, [:site_id, :cart_id],
      where: expr(not is_nil(order_id) and is_nil(for_order_id))
  end

  @doc "What the buyer was asked for."
  @spec total(struct()) :: MishkaCommerce.Money.t()
  def total(%__MODULE__{total_minor: minor, currency: currency}) do
    {:ok, money} = MishkaCommerce.Money.new(minor, currency)
    money
  end
end
