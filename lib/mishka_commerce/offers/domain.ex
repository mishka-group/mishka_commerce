# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Domain do
  @moduledoc """
  The offers' part of the domain (`MishkaCommerce`): the discounts of a store, their codes and their uses. All of it needs
  `admin:dashboard:commerce:discount`. What a checkout or an order asks is in `MishkaCommerce.Offers`.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Offers.Discount do
      define :list_discounts, action: :list
      define :get_discount, action: :read, get_by: [:id]
      define :master_get_discount, action: :master_get, get_by: [:id]
      define :create_discount, action: :create
      define :update_discount, action: :update
      define :duplicate_discount, action: :duplicate, args: [:discount_id]
      define :pause_discount, action: :pause
      define :resume_discount, action: :resume
      define :start_discount, action: :start_now
      define :put_discount_back, action: :put_back
      define :make_discount_codes, action: :make_codes, args: [:count]
      define :drop_discount_codes, action: :drop_codes
      define :remove_discount, action: :remove
      define :restore_discount, action: :restore

      define :system_lock_discount,
        action: :system_lock,
        args: [:id],
        not_found_error?: false
    end

    resource MishkaCommerce.Offers.DiscountCode do
      define :discount_codes, action: :batch_of, args: [:discount_id]
    end

    resource MishkaCommerce.Offers.DiscountUse do
      define :discount_uses, action: :of_discount, args: [:discount_id]
    end

    resource MishkaCommerce.Offers.CodesForm
    resource MishkaCommerce.Offers.CodeFile
  end
end
