# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Domain do
  @moduledoc """
  The returns area's part of the domain (`MishkaCommerce`): what buyers send back, why, and the credit notes. It needs
  `admin:dashboard:commerce:return`, and to settle one `admin:dashboard:commerce:refund`.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Returns.Return do
      define :get_return, action: :read, get_by: [:id]
      define :master_get_return, action: :master_get, get_by: [:id]
      define :returns_of_order, action: :of_order, args: [:order_id]
      define :ask_return, action: :ask, args: [:order_id, :pieces]
      define :choose_return, action: :choose
      define :approve_return, action: :approve
      define :take_back_return_approval, action: :take_back_approval
      define :decline_return, action: :decline, args: [:decline_reason]
      define :receive_return, action: :receive
      define :return_not_received, action: :not_received
      define :settle_return, action: :settle, args: [:return_id]
      define :take_back_another, action: :take_back_another, args: [:return_id]
    end

    resource MishkaCommerce.Returns.AskForm
    resource MishkaCommerce.Returns.WayForm
    resource MishkaCommerce.Returns.ReasonForm
    resource MishkaCommerce.Returns.RulesForm
    resource MishkaCommerce.Returns.ReturnLine
    resource MishkaCommerce.Returns.CreditNote

    resource MishkaCommerce.Returns.ReasonRow do
      define :say_return_reason, action: :say, args: [:key]
      define :add_return_reason, action: :add
      define :change_return_reason, action: :change
    end
  end
end
