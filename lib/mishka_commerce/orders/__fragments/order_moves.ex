# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Fragments.OrderMoves do
  @moduledoc """
  What moves an order once it is placed (`MishkaCommerce.Orders.Order`): along the steps, on hold and back, its money, and
  its end. Each writes what it did into the history, in its own transaction.

  | Action | Who | Does |
  |---|---|---|
  | `:move` | a person, `order_move` | reaches the next step of the flow |
  | `:step_back` | a person, `order_move` | takes the last step back, for Undo |
  | `:system_reach` | the area | reaches any later step: the money, another part of the shop |
  | `:system_follow` | the area | stands where its parcels are (`MishkaCommerce.Delivery.Follow`) |
  | `:hold`, `:release` | a person, `order_move` | keeps it from moving, and lets it go |
  | `:hold_for_risk` | the area, and a person who takes a release back, `order_move` | holds it for the risk of its payment |
  | `:answer_risk`, `:look_again` | a person, `order_move` | says that the risk is fine, and takes that back |
  | `:change` | a person, `order_place` | other quantities, lines, delivery or address (`MishkaCommerce.Orders.Changing`) |
  | `:go_on_unpaid` | a person, `payment` | lets it go on though a part of its money is missing |
  | `:cancel` | a person, `order_cancel` | ends it, once its money is back. The stock and the discounts are free again |
  | `:give_back` | a person, `refund` | gives money of it back (`MishkaCommerce.Orders.GivingBack`) |
  | `:cancel_and_give_back` | a person, `order_cancel` and `refund` | gives all its money back and ends it |
  | `:system_end_unpaid` | the area | ends one whose first money never came (`MishkaCommerce.Orders.Unpaid`) |
  | `:system_count` | the area | writes how its money stands |
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, authorizers: [Ash.Policy.Authorizer]
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Signals, as: Buyers
  alias MishkaCommerce.Events
  alias MishkaCommerce.Orders.Actions.GiveBack

  alias MishkaCommerce.Orders.Changes.{
    Amended,
    Cancelled,
    CatchesUp,
    EndsUnpaid,
    GoesOn,
    Happened,
    Sells
  }

  alias MishkaCommerce.Orders.Changes.{Money, Now, OnItsWay, Reach}
  alias MishkaCommerce.Orders.{Facts, Signals}
  alias MishkaCommerce.Permissions
  alias MishkaCommerce.Resources.Changes.{Ask, Tell}

  @needed dgettext_noop("errors", "is required")

  actions do
    update :move do
      description "Reaches the next step. Asked again for the step it is at, it changes nothing."
      require_atomic? false
      accept []
      argument :to, :string, allow_nil?: false
      argument :words, :string, constraints: [max_length: 200]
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

    update :system_follow do
      description "Stands where its parcels brought it, on or back."
      require_atomic? false
      accept []
      argument :to, :string, allow_nil?: false
      change {Reach, how: :follow}

      emit Signals, :order_moved,
        dynamic?: true,
        description: "When it stands somewhere else now."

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
      change set_attribute(:held_for, :person)
      change {Happened, kind: :hold}
      change {Tell, notice: Events.order_changed(), payload: &Facts.payload/1}
    end

    update :hold_for_risk do
      description "Keeps an order whose payment looks risky from moving until somebody looked at it."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {Ask, question: Events.order_before_change(), payload: &Facts.asked/2, on: :state}
      change Now
      change set_attribute(:held_at, &DateTime.utc_now/0)
      change set_attribute(:held_for, :risk)
      change set_attribute(:risk_answered_at, nil)
      change {Happened, kind: :hold}
      change {Tell, notice: Events.order_changed(), payload: &Facts.payload/1}
    end

    update :answer_risk do
      description "Says that somebody looked at the risk of the payment, and it is fine."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {Ask, question: Events.order_before_change(), payload: &Facts.asked/2, on: :state}
      change Now
      change set_attribute(:risk_answered_at, &DateTime.utc_now/0)
      change {Happened, kind: :risk_answered}
      change {Tell, notice: Events.order_changed(), payload: &Facts.payload/1}
    end

    update :look_again do
      description "Takes the answer about the risk back."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change {Ask, question: Events.order_before_change(), payload: &Facts.asked/2, on: :state}
      change Now
      change set_attribute(:risk_answered_at, nil)
      change {Happened, kind: :look_again}
      change {Tell, notice: Events.order_changed(), payload: &Facts.payload/1}
    end

    update :system_to_pack do
      description "What a rule says to who packs it: that it is one of the first, and a line on its slip."
      accept [:pack_first, :slip_lines]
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
      change set_attribute(:held_for, nil)
      change set_attribute(:risk_answered_at, &DateTime.utc_now/0), where: [present(:risk)]
      change {Happened, kind: :release}
      change OnItsWay
      change CatchesUp
      change {Tell, notice: Events.order_changed(), payload: &Facts.payload/1}
    end

    update :change do
      description "Changes what is in the order, how it is sent or where, before it is packed (`MishkaCommerce.Orders.Changing`)."
      require_atomic? false

      accept [
        :items,
        :discount,
        :delivery_price,
        :delivery,
        :tax_total,
        :tax_included,
        :tax,
        :ship_to,
        :total
      ]

      argument :lines, {:array, :map}, allow_nil?: false, constraints: [min_length: 1]
      argument :seen, :integer
      validate {TenantContext, require_master: false}
      change {Ask, question: Events.order_before_change(), payload: &Facts.asked/2, on: :lines}
      change Amended
      change Sells

      emit Signals, :order_sold,
        dynamic?: true,
        description: "When it adds more or less to its day than it did."

      emit Signals, :order_changed,
        fields: [:test, :version, order_id: :id],
        description: "With its new lines and amounts."

      change {Tell, notice: Events.order_changed(), payload: &Facts.payload/1}
    end

    update :go_on_unpaid do
      description "Lets an order go on of which only a part was paid. Who did it, and what is missing, is in its history."
      require_atomic? false
      accept []
      argument :why, :string, constraints: [max_length: 200]
      validate {TenantContext, require_master: false}
      change {Ask, question: Events.order_before_change(), payload: &Facts.asked/2, on: :state}
      change Now
      change GoesOn
      change OnItsWay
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
      change Sells

      emit Signals, :order_sold,
        dynamic?: true,
        description: "When it adds more or less to its day than it did."

      change {Happened, kind: :cancelled}
      emit Signals, :order_ended, dynamic?: true, description: "Once it is ended."
      change {Tell, notice: Events.order_changed(), payload: &Facts.payload/1}
    end

    action :give_back, :struct do
      description "Gives money of the order back to its buyer, all that is left or `amount`. Final."
      constraints instance_of: MishkaCommerce.Orders.Order
      argument :order_id, :uuid, allow_nil?: false
      argument :press, :string, allow_nil?: false, constraints: [max_length: 100]
      argument :amount, Amount, constraints: [min: "0.0001"]
      argument :why, :string, constraints: [max_length: 200]
      run GiveBack
    end

    action :cancel_and_give_back, :struct do
      description "Gives all the money of the order back and ends it. Asked again, it goes on where it stopped. Final."
      constraints instance_of: MishkaCommerce.Orders.Order
      argument :order_id, :uuid, allow_nil?: false
      argument :why, :string, constraints: [max_length: 200]
      run {GiveBack, cancel: true}
    end

    update :system_end_unpaid do
      description "Ends an order whose first money never came, or lets it wait on when the store wants that by now."
      require_atomic? false
      accept []
      change EndsUnpaid
      emit Signals, :order_ended, dynamic?: true, description: "Once it is ended."
      change {Tell, news: &Facts.end_news/1}
    end

    update :system_count do
      description "Writes how the order's money stands, counted from its payments."
      require_atomic? false
      accept [:payment_way, :payment_state, :paid, :refunded, :disputed, :risk]
      change Money
      change Sells

      emit Signals, :order_sold,
        dynamic?: true,
        description: "When it adds more or less to its day than it did."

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
    policy action([
             :move,
             :step_back,
             :hold,
             :release,
             :hold_for_risk,
             :answer_risk,
             :look_again
           ]) do
      authorize_if {AccessPermissions, permissions: Permissions.names(:order_move)}
    end

    policy action([:give_back, :cancel_and_give_back]) do
      authorize_if {AccessPermissions, permissions: Permissions.names(:refund)}
    end

    policy action([:cancel, :cancel_and_give_back]) do
      authorize_if {AccessPermissions, permissions: Permissions.names(:order_cancel)}
    end

    policy action(:change) do
      authorize_if {AccessPermissions, permissions: Permissions.names(:order_place)}
    end

    policy action(:go_on_unpaid) do
      authorize_if {AccessPermissions, permissions: Permissions.names(:payment)}
    end

    policy action([
             :system_reach,
             :system_follow,
             :system_to_pack,
             :system_count,
             :system_end_unpaid,
             :system_tax_told,
             :system_move
           ]) do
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
