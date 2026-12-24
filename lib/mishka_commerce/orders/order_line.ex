# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.OrderLine do
  @moduledoc """
  One line of an order, as it was sold: the name, the options, the price, the discount and the tax of that day. The product
  may change or go; the line stays, so it keeps the ids of the product and the variant and no key to them. It keeps its
  look too, drawn by `MishkaCommerceWeb.Components.swatch/1`.

  `product_data` and `variant_data` are what the product's kind kept with them when it was sold: which file, which licence.
  Lines are written with their order. Only a person of the store who changes the order before it is packed changes them
  (`MishkaCommerce.Orders.Changing`). The database holds that a line adds up.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Resources.Fragments.OrderPolicies,
      MishkaCommerce.Orders.Fragments.OfOrder
    ]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Amount

  @names ["admin:dashboard:commerce:order", "admin:api:commerce:order"]
  @staff_only [:product_data, :variant_data, :custom]

  postgres do
    table "mishka_commerce_order_lines"

    custom_indexes do
      index [:order_id, :position]
      index [:site_id, :product_id, :placed_at], where: "product_id IS NOT NULL"
      index [:site_id, "lower(sku)"], name: "mishka_commerce_order_lines_sku_index"
    end

    check_constraints do
      check_constraint :total, "order_line_adds_up",
        check:
          "quantity > 0 AND LEAST((unit).amount, (discount).amount, (tax).amount, (total).amount) >= 0 AND (total).amount = (unit).amount * quantity - (discount).amount",
        message: "a line costs its unit times its quantity, less its discount"

      check_constraint :total, "order_line_one_currency",
        check:
          "(unit).currency_code = (total).currency_code AND (discount).currency_code = (total).currency_code AND (tax).currency_code = (total).currency_code",
        message: "every amount of a line is of one currency"
    end
  end

  actions do
    read :my_lines do
      description "The lines of one order of the signed-in buyer."
      argument :order_id, :uuid, allow_nil?: false
      filter expr(order_id == ^arg(:order_id) and order.named)
      prepare build(sort: [position: :asc])
    end

    create :system_write do
      primary? true

      accept [
        :order_id,
        :position,
        :placed_at,
        :reference,
        :product_id,
        :variant_id,
        :name,
        :variant_name,
        :sku,
        :kind,
        :image,
        :look,
        :option_values,
        :product_data,
        :variant_data,
        :custom,
        :weight_grams,
        :delivered,
        :quantity,
        :unit,
        :discount,
        :tax,
        :total
      ]
    end

    update :system_amend do
      description "Other amounts of a line, as its order was changed."
      accept [:position, :quantity, :discount, :tax, :total]
    end

    destroy :system_drop do
      description "A line that was taken out of its order."
    end
  end

  policies do
    policy action(:my_lines) do
      forbid_unless actor_present()
      authorize_if expr(order.customer.user_id == ^actor(:id))
    end

    policy action([:system_write, :system_amend, :system_drop]) do
      forbid_if always()
    end
  end

  field_policies do
    field_policy @staff_only do
      authorize_if {AccessPermissions, permissions: @names}
    end

    field_policy :* do
      authorize_if always()
    end
  end

  attributes do
    attribute :position, :integer, allow_nil?: false, public?: true

    attribute :placed_at, :utc_datetime_usec do
      allow_nil? false

      description "When its order was placed, so what a product sold is counted from the lines alone."
    end

    attribute :reference, :string do
      allow_nil? false
      public? true
      constraints max_length: 100
      description "What names the line in the cart and in the answer of the tax."
    end

    attribute :product_id, :uuid, public?: true
    attribute :variant_id, :uuid, public?: true
    attribute :name, :string, allow_nil?: false, public?: true
    attribute :variant_name, :string, public?: true
    attribute :sku, :string, public?: true, constraints: [max_length: 120]
    attribute :kind, :string, public?: true, constraints: [max_length: 60]
    attribute :image, :string, public?: true, constraints: [max_length: 2000]

    attribute :look, :map do
      public? true
      filterable? false
      sortable? false

      description "What it was drawn with when it was sold (`MishkaCommerce.Catalogue.Look`): a photo, or a colour and an icon."
    end

    attribute :option_values, :map do
      allow_nil? false
      default %{}
      public? true
      description "What the buyer picked, by the name of the option: Size is 250 ml."
    end

    for name <- @staff_only do
      attribute name, :map,
        allow_nil?: false,
        default: %{},
        public?: true,
        filterable?: false,
        sortable?: false
    end

    attribute :weight_grams, :integer, public?: true

    attribute :delivered, :boolean do
      allow_nil? false
      default true
      public? true
      description "Whether it has to be sent or picked up. A file has not."
    end

    attribute :quantity, :integer, allow_nil?: false, public?: true
    attribute :unit, Amount, allow_nil?: false, public?: true
    attribute :discount, Amount, allow_nil?: false, public?: true
    attribute :tax, Amount, allow_nil?: false, public?: true
    attribute :total, Amount, allow_nil?: false, public?: true
  end

  calculations do
    calculate :currency, :string, expr(total[:currency]) do
      public? true
      description "The currency of every amount it has."
    end

    calculate :worth, :decimal, expr(total[:amount]) do
      description "What it cost, as a number a sum is made of. Its `currency` says of what."
    end
  end

  identities do
    identity :one_per_store, [:id]
  end
end
