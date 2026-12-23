# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.DiscountUse do
  @moduledoc """
  One use of a discount by one order, written as the order is placed (`MishkaCommerce.Offers.take/3`) and marked
  `returned_at` when the order is cancelled (`give_back/2`). An order uses a discount once.

  `amount` came off the items and `delivery` off the delivery, `sales` is what the order came to.
  `day` is the day in the store's time zone.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    notifiers: [Ash.Notifier.PubSub],
    fragments: [
      MishkaCommerce.Resources.Fragments.DiscountPolicies,
      MishkaCommerce.Buyers.Fragments.OfCustomer
    ]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.{Helpers, Signals}
  alias MishkaCommerce.Offers.{Discount, DiscountCode}

  postgres do
    table "mishka_commerce_discount_uses"

    references do
      reference :discount, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
      reference :code, on_delete: :nilify
    end

    check_constraints do
      check_constraint :amount, "discount_use_amounts",
        check: "(amount).amount >= 0 AND (delivery).amount >= 0 AND (sales).amount >= 0",
        message: "is less than nothing"

      check_constraint :amount, "discount_use_one_currency",
        check:
          "(amount).currency_code = currency AND (delivery).currency_code = currency AND (sales).currency_code = currency",
        message: "is in another currency than the order"
    end

    custom_indexes do
      index [:discount_id, :inserted_at]
      index [:customer_id, :discount_id]
      index [:day]
      index [:code_id], where: "code_id IS NOT NULL", all_tenants?: true
    end
  end

  actions do
    read :of_discount do
      description "The uses of one discount, the newest first."
      argument :discount_id, :uuid, allow_nil?: false
      filter expr(discount_id == ^arg(:discount_id) and is_nil(returned_at))
      prepare build(sort: [inserted_at: :desc, id: :desc])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :system_write do
      primary? true

      accept [
        :order_id,
        :discount_id,
        :code_id,
        :customer_id,
        :named,
        :currency,
        :amount,
        :delivery,
        :sales,
        :day
      ]
    end

    update :system_return do
      accept []
      change set_attribute(:returned_at, &DateTime.utc_now/0)
    end

    update :system_move do
      description "Gives the use to the customer another was merged into."
      accept [:customer_id]
    end
  end

  policies do
    policy action([:system_write, :system_return, :system_move]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "discounts", "changed"], transform: &__MODULE__.of_discount/1
    publish :system_return, ["area", "discounts", "changed"], transform: &__MODULE__.of_discount/1
  end

  attributes do
    attribute :order_id, :uuid, allow_nil?: false, public?: true

    attribute :named, :boolean do
      allow_nil? false
      default false
      public? true

      description "Whether the shop knew the buyer, or somebody typed the email. Each is counted against its own kind."
    end

    attribute :currency, :string do
      allow_nil? false
      public? true
      constraints min_length: 3, max_length: 3
    end

    attribute :amount, Amount, allow_nil?: false, public?: true, constraints: [min: 0]

    attribute :delivery, Amount, allow_nil?: false, public?: true, constraints: [min: 0]
    attribute :sales, Amount, allow_nil?: false, public?: true, constraints: [min: 0]
    attribute :day, :date, allow_nil?: false, public?: true
    attribute :returned_at, :utc_datetime_usec, public?: true, writable?: false
  end

  relationships do
    belongs_to :discount, Discount, allow_nil?: false, attribute_public?: true
    belongs_to :code, DiscountCode, attribute_public?: true
  end

  signals_in do
    from Signals do
      on :customer_merged, :system_move,
        read_action: :system_of_customer,
        args: [customer_id: :from_id],
        inputs: [customer_id: :to_id]
    end
  end

  calculations do
    calculate :given, Amount, expr(amount + delivery)
  end

  identities do
    identity :one_an_order, [:order_id, :discount_id]
    identity :one_code_an_order, [:code_id, :order_id]
  end

  @doc "A broadcast of a use is of its discount, whose line and page changed: its id and its store alone."
  @spec of_discount(Ash.Notifier.Notification.t()) :: Ash.Notifier.Notification.t()
  def of_discount(%{data: %{discount_id: id, site_id: site_id}} = heard),
    do: Helpers.only_ids(%{heard | resource: Discount, data: %{id: id, site_id: site_id}})
end
