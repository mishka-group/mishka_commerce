# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Hold do
  @moduledoc """
  The units one checkout or one order keeps (`MishkaCommerce.Stock`), its `lines` say of what and where
  from.

      held ──take──▶ taken ──ship──▶ sent
        │              │
        └─release──────┴──▶ released

  It is one row for the whole cart, so it ends once: the sale, the buyer who leaves and the clock each
  update the row where it still is `held`, and the database lets one of them through.

    * `held` is a checkout's, until `expires_at`. The trigger `:release_expired` gives back what is past
      it, and may run twice or beside the others.
    * `taken` is an order's: nothing takes it back but the order.
    * `sent` and `released` hold nothing any more.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [AshOban, AshStateMachine],
    fragments: [
      MishkaCommerce.Stock.Fragments.Kept,
      MishkaCommerce.Resources.Fragments.StockPolicies
    ]

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCommerce.Stock.Changes.GiveBack

  postgres do
    table "mishka_commerce_stock_holds"
    identity_wheres_to_sql one_a_cart: "state = 'held'"

    custom_indexes do
      index [:expires_at], where: "state = 'held'", all_tenants?: true
    end
  end

  oban do
    triggers do
      trigger :release_expired do
        action :system_expire
        read_action :system_expired
        use_tenant_from_record? true
        where expr(state == :held and expires_at <= now())
        scheduler_cron "* * * * *"
        queue :commerce
        max_attempts 5
        scheduler_module_name MishkaCommerce.Stock.Hold.ReleaseExpiredScheduler
        worker_module_name MishkaCommerce.Stock.Hold.ReleaseExpiredWorker
      end
    end
  end

  state_machine do
    initial_states [:held, :taken]
    default_initial_state :held

    transitions do
      transition :system_take, from: :held, to: :taken
      transition :system_send, from: :taken, to: :sent
      transition :system_release, from: [:held, :taken], to: :released
      transition :system_expire, from: :held, to: :released
      transition :system_reopen, from: [:sent, :released], to: :taken
    end
  end

  actions do
    read :system_expired do
      description "What is past its time in every store."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    create :system_hold do
      description "Opens a checkout's hold, or gives the one it has more time."
      accept [:cart_id, :expires_at]
      upsert? true
      upsert_identity :one_a_cart
      upsert_fields [:expires_at, :updated_at]
    end

    create :system_hold_taken do
      description "Opens an order's hold, or finds the one it has."
      accept [:cart_id, :order_id]
      upsert? true
      upsert_identity :one_an_order
      upsert_fields [:updated_at]
      change set_attribute(:state, :taken)
    end

    update :system_take do
      description "Gives a checkout's hold to its order."
      accept [:order_id]
      change transition_state(:taken)
      change set_attribute(:expires_at, nil)
    end

    update :system_extend do
      description "Gives a checkout more time."
      accept [:expires_at]
    end

    update :system_send do
      description "Ends a hold whose last unit was shipped."
      change transition_state(:sent)
    end

    update :system_release do
      description "Ends a hold. Whoever ends it gives its units back."
      change transition_state(:released)
    end

    update :system_reopen do
      description "Lets an order keep units again after its last was shipped or given back."
      change transition_state(:taken)
    end

    update :system_expire do
      description "Ends a checkout's hold whose time is over, and gives its units back."
      require_atomic? false
      change filter(expr(state == :held and expires_at <= now()))
      change transition_state(:released)
      change GiveBack
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action([
             :system_expired,
             :system_hold,
             :system_hold_taken,
             :system_take,
             :system_extend,
             :system_send,
             :system_release,
             :system_reopen,
             :system_expire
           ]) do
      forbid_if always()
    end
  end

  attributes do
    attribute :state, :atom do
      allow_nil? false
      default :held
      public? true
      constraints one_of: [:held, :taken, :sent, :released]
    end

    attribute :cart_id, :uuid, public?: true
    attribute :order_id, :uuid, public?: true
    attribute :expires_at, :utc_datetime_usec, public?: true
  end

  relationships do
    has_many :lines, MishkaCommerce.Stock.HoldLine
  end

  identities do
    identity :one_a_cart, [:cart_id] do
      where expr(state == :held)
    end

    identity :one_an_order, [:order_id]
  end
end
