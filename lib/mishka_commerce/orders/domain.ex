# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Domain do
  @moduledoc """
  The orders area's part of the domain (`MishkaCommerce`): the orders of a store with their lines and their history, and the
  steps they go through. What the system asks, a courier's word or the steps of one order, is in `MishkaCommerce.Orders`.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Orders.Order do
      define :list_orders, action: :read
      define :get_order, action: :read, get_by: [:id]
      define :get_order_by_number, action: :read, get_by: [:number]
      define :master_get_order, action: :master_get, get_by: [:id]
      define :orders_of_customer, action: :of_customer, args: [:customer_id]
      define :my_orders, action: :my_orders
      define :my_order, action: :my_order, args: [:number]
      define :place_order_by_hand, action: :place_by_hand, args: [:id, :snapshot]
      define :save_order_fields, action: :save_fields, args: [:custom]
      define :move_order, action: :move, args: [:to]
      define :step_order_back, action: :step_back, args: [:from]
      define :hold_order, action: :hold, args: [:hold_reason]
      define :release_order, action: :release
      define :hold_order_for_risk, action: :hold_for_risk
      define :answer_order_risk, action: :answer_risk
      define :look_at_order_risk_again, action: :look_again
      define :let_order_go_on, action: :go_on_unpaid
      define :cancel_order, action: :cancel
      define :give_order_money_back, action: :give_back, args: [:order_id, :press]
      define :cancel_and_refund_order, action: :cancel_and_give_back, args: [:order_id]
    end

    resource MishkaCommerce.Orders.OrderLine do
      define :order_lines, action: :read
      define :my_order_lines, action: :my_lines, args: [:order_id]
    end

    resource MishkaCommerce.Orders.OrderEvent do
      define :order_history, action: :of_order, args: [:order_id]
      define :note_on_order, action: :write_note, args: [:order_id, :words]
    end

    resource MishkaCommerce.Orders.FlowStep do
      define :flow_steps, action: :in_order
      define :flow_step, action: :read, get_by: [:id]
      define :flow_report, action: :report
      define :add_flow_step, action: :add
      define :update_flow_step, action: :update
      define :use_first_step_name, action: :use_first_name
      define :show_flow_step, action: :show_to_buyer, args: [:buyer_sees]
      define :move_flow_step, action: :move_to, args: [:to]
      define :remove_flow_step, action: :remove
      define :restore_flow_step, action: :restore
    end

    resource MishkaCommerce.Orders.NewForm
    resource MishkaCommerce.Orders.RefundForm
    resource MishkaCommerce.Orders.ChangeForm
    resource MishkaCommerce.Orders.PlaceForm

    resource MishkaCommerce.Orders.FlowRow do
      define :flow_cards, action: :read
    end
  end
end
