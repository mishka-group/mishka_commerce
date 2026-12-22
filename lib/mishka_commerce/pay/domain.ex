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
    resource MishkaCommerce.Pay.Connection do
      define :pay_connections, action: :read
      define :pay_connection, action: :of_provider, args: [:provider], not_found_error?: false
      define :connect_provider, action: :connect
      define :save_provider_keys, action: :save_keys
      define :set_provider_mode, action: :set_mode, args: [:mode]
      define :reconnect_provider, action: :reconnect
      define :disconnect_provider, action: :disconnect
    end

    resource MishkaCommerce.Pay.Way do
      define :pay_ways, action: :in_order
      define :offer_pay_way, action: :offer
      define :withhold_pay_way, action: :withhold
      define :move_pay_way_up, action: :move_up
      define :move_pay_way_down, action: :move_down
      define :move_pay_way, action: :move_to, args: [:to]
      define :write_buyer_text, action: :write_buyer_text, args: [:buyer_text]
    end

    resource MishkaCommerce.Pay.Checkout do
      define :pay_checkouts, action: :read
      define :pay_checkout, action: :read, get_by: [:id]
    end

    resource MishkaCommerce.Pay.Payment do
      define :payments, action: :read
      define :payment, action: :read, get_by: [:id]
      define :payments_that_need_you, action: :needs_you
      define :put_payment_away, action: :put_away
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

    resource MishkaCommerce.Pay.TaxRegistration do
      define :tax_registrations, action: :read
      define :collect_tax, action: :collect
      define :stop_collecting_tax, action: :stop
      define :write_tax_number, action: :write_number, args: [:tax_number]
    end

    if :offline_payment in MishkaPay.Ash.Resource.Kinds.kinds() do
      resource MishkaCommerce.Pay.OfflinePayment
    end
  end
end
