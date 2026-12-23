# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Fragments.OrderMoves do
  @moduledoc """
  What moves an order once it is placed (`MishkaCommerce.Orders.Order`): along the steps, on hold and back, its money, and
  its end. Each writes what it did into the history, in its own transaction.

  | Action | Who | Does |
  |---|---|---|
  | `:move` | a person | reaches the next step of the flow |
  | `:step_back` | a person | takes the last step back, for Undo |
  | `:system_reach` | the area | reaches any later step: the courier, the money |
  | `:hold`, `:release` | a person | keeps it from moving, and lets it go |
  | `:cancel` | a person | ends it, once its money is back. The stock and the discounts are free again |
  | `:system_count` | the area | writes how its money stands |
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, authorizers: [Ash.Policy.Authorizer]
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Buyers.Signals, as: Buyers
  alias MishkaCommerce.Events
  alias MishkaCommerce.Orders.Changes.{Cancelled, Happened, Money, Now, Reach}
  alias MishkaCommerce.Orders.{Facts, Signals}
  alias MishkaCommerce.Resources.Changes.{Ask, Tell}

  @needed dgettext_noop("errors", "is required")

  actions do
    update :move do
      description "Reaches the next step. Asked again for the step it is at, it changes nothing."
      require_atomic? false
      accept []
      argument :to, :string, allow_nil?: false
      validate {TenantContext, require_master: false}
      change {Reach, how: :next}
      emit Signals, :order_moved, dynamic?: true, description: "When it reached the step now."
      change {Tell, news: &Facts.step_news/1}
    end

    update :step_back do
      description "Takes the step it is at back, `from`, so an order somebody moved meanwhile stays."
      require_atomic? false
      accept []
      argument :from, :string, allow_nil?: false
      validate {TenantContext, require_master: false}
      change {Reach, how: :back}
      emit Signals, :order_moved, dynamic?: true, description: "When it went back now."
      change {Tell, news: &Facts.step_news/1}
    end

    update :system_reach do
      description "Reaches the step a parcel, a courier or the money brought it to, past any before it."
      require_atomic? false
      accept []
      argument :to, :string, allow_nil?: false
      change {Reach, how: :any}
      emit Signals, :order_moved, dynamic?: true, description: "When it reached the step now."
      change {Tell, news: &Facts.step_news/1}
    end

    update :hold do
      description "Keeps the order from moving until somebody releases it."
      require_atomic? false
      accept [:hold_reason]
      validate {TenantContext, require_master: false}
      validate present(:hold_reason), message: @needed
      change {Ask, question: Events.order_before_change(), payload: &Facts.asked/2, on: :state}
      change Now
      change set_attribute(:held_at, &DateTime.utc_now/0)
      change {Happened, kind: :hold}
      change {Tell, notice: Events.order_changed(), payload: &Facts.payload/1}
    end

    update :release do
      description "Lets an order on hold move again."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {Ask, question: Events.order_before_change(), payload: &Facts.asked/2, on: :state}
      change Now
      change set_attribute(:held_at, nil)
      change set_attribute(:hold_reason, nil)
      change {Happened, kind: :release}
      change {Tell, notice: Events.order_changed(), payload: &Facts.payload/1}
    end

    update :cancel do
      description "Ends an order that is not delivered and holds no money. Final."
      require_atomic? false
      accept [:end_reason]
      validate {TenantContext, require_master: false}
      change {Ask, question: Events.order_before_change(), payload: &Facts.asked/2, on: :state}
      change Now
      change Cancelled
      change {Happened, kind: :cancelled}
      emit Signals, :order_ended, dynamic?: true, description: "Once it is ended."
      change {Tell, notice: Events.order_changed(), payload: &Facts.payload/1}
    end

    update :system_count do
      description "Writes how the order's money stands, counted from its payments."
      require_atomic? false
      accept [:payment_state, :paid_minor, :refunded_minor, :disputed]
      change Money

      emit Signals, :order_money,
        dynamic?: true,
        description: "When an amount or the state changed."

      change {Tell, news: &Facts.money_news/1}
    end

    update :system_tax_told do
      accept []
      change set_attribute(:tax_told_at, &DateTime.utc_now/0)
    end

    update :system_move do
      description "Hands the order to the customer another was merged into."
      accept [:customer_id]
    end
  end

  policies do
    policy action([:system_reach, :system_count, :system_tax_told, :system_move]) do
      forbid_if always()
    end
  end

  signals_in do
    from Buyers do
      on :customer_merged, :system_move,
        read_action: :system_of_customer,
        args: [customer_id: :from_id],
        inputs: [customer_id: :to_id]
    end
  end
end
