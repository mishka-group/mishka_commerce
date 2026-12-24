# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Domain do
  @moduledoc """
  The buyers' part of the domain (`MishkaCommerce`): customers and what a store keeps of them.

  What starts with `my_` is a signed-in buyer's own. The rest needs `admin:dashboard:commerce:customer`. What
  a checkout, an order or a job asks is in `MishkaCommerce.Buyers`.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Buyers.Customer do
      define :list_customers, action: :list
      define :untaxed_customers, action: :untaxed
      define :get_customer, action: :read, get_by: [:id]
      define :master_get_customer, action: :master_get, get_by: [:id]
      define :customers_merged_with, action: :merged_with, args: [:id]
      define :create_customer, action: :create
      define :update_customer, action: :update
      define :tag_customer, action: :add_tag, args: [:tag]
      define :untag_customer, action: :remove_tag, args: [:tag]
      define :block_customer, action: :block, args: [:block_reason]
      define :unblock_customer, action: :unblock
      define :set_customer_tax_number, action: :set_tax_number, args: [:tax_number]
      define :stop_customer_tax, action: :stop_tax, args: [:no_tax_reason]
      define :charge_customer_tax, action: :charge_tax
      define :save_customer_fields, action: :save_fields, args: [:custom]
      define :merge_customer, action: :merge, args: [:other_id]
      define :my_profile, action: :my_profile
      define :update_my_profile, action: :my_update
    end

    resource MishkaCommerce.Buyers.Address do
      define :add_address, action: :create, args: [:customer_id]
      define :update_address, action: :update
      define :send_parcels_here, action: :send_here, get_by: [:id]
      define :remove_address, action: :destroy
      define :my_addresses, action: :my_addresses
      define :add_my_address, action: :my_add_address
      define :update_my_address, action: :my_update_address
      define :remove_my_address, action: :my_remove_address
    end

    resource MishkaCommerce.Buyers.CustomerNote do
      define :customer_notes, action: :of_customer, args: [:customer_id]
      define :note_customer, action: :create, args: [:customer_id, :text]
      define :remove_customer_note, action: :destroy
    end

    resource MishkaCommerce.Buyers.Consent do
      define :customer_consent, action: :of_kind, args: [:customer_id, :kind], get?: true
      define :give_consent, action: :give, args: [:customer_id, :kind]
      define :withdraw_consent, action: :withdraw
      define :my_consents, action: :my_consents
      define :give_my_consent, action: :my_give, args: [:kind, :text_shown]
      define :withdraw_my_consent, action: :my_withdraw
    end

    resource MishkaCommerce.Buyers.StoreCredit do
      define :customer_credit, action: :of_customer, args: [:customer_id]
      define :change_credit_by_hand, action: :by_hand, args: [:customer_id]
      define :my_credit, action: :my_credit
    end

    resource MishkaCommerce.Buyers.Segment do
      define :list_segments, action: :read
      define :get_segment, action: :read, get_by: [:id]
      define :master_get_segment, action: :master_get, get_by: [:id]
      define :create_segment, action: :create
      define :update_segment, action: :update
      define :remove_segment, action: :destroy
    end

    resource MishkaCommerce.Buyers.SegmentMember
    resource MishkaCommerce.Buyers.SegmentFile

    resource MishkaCommerce.Buyers.TagForm
    resource MishkaCommerce.Buyers.TaxForm
    resource MishkaCommerce.Buyers.MergeForm

    resource MishkaCommerce.Buyers.CustomerEvent do
      define :customer_history, action: :of_customer, args: [:customer_id]
    end
  end
end
