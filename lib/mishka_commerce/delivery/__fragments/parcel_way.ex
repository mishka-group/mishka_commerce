# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.ParcelWay do
  @moduledoc """
  The dark band of the page One parcel (#45) for `MishkaCommerce.Delivery.Shipment`: a table of the one parcel the page names (`fixed_filters={%{parcel: id}}`), so it moves
  by itself as the courier says more.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerceWeb.Parts.Delivery.ParcelWords

  mishka_gervaz do
    table do
      identity do
        name :commerce_parcel_way
        route "/admin/dashboard/commerce/shipments"
        stream_name :commerce_parcel_way
      end

      source do
        actions do
          read {:master_read, :read}
          get {:master_get, :read}
          destroy :read
        end

        preload do
          always [:scans, :moves]
        end
      end

      columns do
        default_sort packed_at: :desc

        column :state do
          label fn -> dgettext("mishka_gervaz", "Where it is") end
        end
      end

      filters do
        filter :parcel, :text do
          visible false
          apply fn query, id, _state -> Ash.Query.filter(query, id == ^id) end
        end
      end

      realtime do
        prefix "commerce:shipment"
        pubsub MishkaCmsCore.PubSub
      end

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Tracking
        template_options testid: "commerce-shipment", entry: {ParcelWords, :way}
      end
    end
  end
end
