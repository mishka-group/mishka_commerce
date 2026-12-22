# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Domain do
  @moduledoc """
  The pay area's part of the domain (`MishkaCommerce`): the payments and disputes of a store, what its
  providers sent, and the places it collects tax in.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Pay.Payment do
      define :payments, action: :read
      define :payment, action: :read, get_by: [:id]
      define :link_payment_order, action: :system_link_order, args: [:order_id]
    end

    resource MishkaCommerce.Pay.Dispute do
      define :disputes, action: :read
      define :link_dispute_order, action: :system_link_order, args: [:order_id]
    end

    resource MishkaCommerce.Pay.InboxEvent do
      define :latest_pay_events, action: :latest, args: [:site_id, :provider]
    end

    resource MishkaCommerce.Pay.WebhookRejection do
      define :latest_pay_rejections, action: :latest, args: [:site_id, :provider]
    end

    if :offline_payment in MishkaPay.Ash.Resource.Kinds.kinds() do
      resource MishkaCommerce.Pay.OfflinePayment
    end
  end
end
