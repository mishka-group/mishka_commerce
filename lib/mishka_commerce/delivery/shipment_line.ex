# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.ShipmentLine do
  @moduledoc """
  What of one line of an order is in a parcel, and how many of it. It keeps what who packs has to know, the name, the SKU, the look and the weight,
  so nobody needs the order with its prices to pack it.

  The units of a line over all its parcels are never more than were bought: whoever packs holds the order while they are counted
  (`MishkaCommerce.Delivery.Parcels.left/2`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    fragments: [
      MishkaCommerce.Resources.Fragments.DeliveryPolicies,
      MishkaCommerce.Delivery.Fragments.OfShipment
    ]

  @kept [:position, :variant_id, :name, :variant_name, :sku, :look, :image, :weight_grams]

  postgres do
    table "mishka_commerce_shipment_lines"

    custom_indexes do
      index [:shipment_id, :position]
      index [:order_line_id]
    end

    check_constraints do
      check_constraint :quantity, "shipment_line_above_zero",
        check: "quantity > 0",
        message: "is more than nothing"
    end
  end

  actions do
    create :system_write do
      primary? true
      accept [:shipment_id, :order_line_id, :quantity | @kept]
    end
  end

  attributes do
    attribute :position, :integer, allow_nil?: false, public?: true
    attribute :order_line_id, :uuid, allow_nil?: false, public?: true
    attribute :variant_id, :uuid, public?: true
    attribute :name, :string, allow_nil?: false, public?: true
    attribute :variant_name, :string, public?: true
    attribute :sku, :string, public?: true, constraints: [max_length: 120]
    attribute :image, :string, public?: true, constraints: [max_length: 2000]

    attribute :look, :map do
      public? true
      filterable? false
      sortable? false
    end

    attribute :weight_grams, :integer, public?: true, description: "Of one piece."
    attribute :quantity, :integer, allow_nil?: false, public?: true
  end

  identities do
    identity :a_line_once, [:shipment_id, :order_line_id]
  end

  @doc "What is copied from the line of the order."
  @spec kept() :: [atom()]
  def kept, do: @kept
end
