# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Domain do
  @moduledoc """
  The delivery's part of the domain (`MishkaCommerce`): zones, their countries and rates, pickup places, the store's own
  delivery and its boxes. All of it needs `admin:dashboard:commerce:delivery`. What a checkout asks is in
  `MishkaCommerce.Delivery`.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Delivery.ShippingZone do
      define :list_shipping_zones, action: :list
      define :get_shipping_zone, action: :read, get_by: [:id]
      define :master_get_shipping_zone, action: :master_get, get_by: [:id]
      define :create_shipping_zone, action: :create
      define :rename_shipping_zone, action: :update
      define :pause_shipping_zone, action: :pause
      define :resume_shipping_zone, action: :resume
      define :take_country_in, action: :take_in, args: [:country]
      define :let_country_out, action: :let_out, args: [:country]
      define :remove_shipping_zone, action: :remove
      define :restore_shipping_zone, action: :restore
    end

    resource MishkaCommerce.Delivery.ZoneCountry
    resource MishkaCommerce.Delivery.CountryRow
    resource MishkaCommerce.Delivery.CourierRow
    resource MishkaCommerce.Delivery.TryPlace

    resource MishkaCommerce.Delivery.ShippingRate do
      define :list_shipping_rates, action: :list
      define :create_shipping_rate, action: :create
      define :update_shipping_rate, action: :update
      define :offer_shipping_rate, action: :offer
      define :withhold_shipping_rate, action: :withhold
      define :put_shipping_rate_first, action: :put_first
      define :put_shipping_rate_back, action: :put_back
      define :remove_shipping_rate, action: :remove
      define :restore_shipping_rate, action: :restore
    end

    resource MishkaCommerce.Delivery.PickupPoint do
      define :list_pickup_points, action: :list
      define :create_pickup_point, action: :create
      define :update_pickup_point, action: :update
      define :remove_pickup_point, action: :remove
      define :restore_pickup_point, action: :restore
    end

    resource MishkaCommerce.Delivery.LocalDelivery do
      define :local_delivery, action: :read, get?: true, not_found_error?: false
      define :create_local_delivery, action: :create
      define :update_local_delivery, action: :update
      define :offer_local_delivery, action: :offer
      define :withhold_local_delivery, action: :withhold
    end

    resource MishkaCommerce.Delivery.Box do
      define :list_boxes, action: :list
      define :create_box, action: :create
      define :update_box, action: :update
      define :make_box_usual, action: :make_usual
      define :remove_box, action: :remove
      define :restore_box, action: :restore
    end

    resource MishkaCommerce.Delivery.Shipment do
      define :list_parcels, action: :read
      define :get_parcel, action: :read, get_by: [:id]
      define :master_get_parcel, action: :master_get, get_by: [:id]
      define :parcels_of_order, action: :of_order, args: [:order_id]
      define :pack_order, action: :pack, args: [:order_id]
      define :open_parcel, action: :open
      define :hand_parcel_over, action: :hand_over
      define :take_parcel_back, action: :take_back
      define :give_parcel, action: :give, args: [:code]
      define :mark_parcel_arrived, action: :arrive
      define :mark_parcel_not_arrived, action: :not_arrived
      define :mark_parcel_lost, action: :lose
      define :mark_parcel_back, action: :come_back
      define :track_parcel, action: :track, args: [:tracking_number]
      define :weigh_parcel, action: :weigh
      define :want_parcel_label, action: :want_label
      define :buy_parcel_label, action: :buy_label, args: [:from, :service]
      define :settle_parcel, action: :settle
      define :ask_about_parcel, action: :ask_courier
      define :report_parcel, action: :report, args: [:words]
    end

    resource MishkaCommerce.Delivery.ShipmentLine
    resource MishkaCommerce.Delivery.TrackingEvent
    resource MishkaCommerce.Delivery.ToSend
    resource MishkaCommerce.Delivery.PickRow
    resource MishkaCommerce.Delivery.PackForm
    resource MishkaCommerce.Delivery.NumberForm
    resource MishkaCommerce.Delivery.FetchForm
  end
end
