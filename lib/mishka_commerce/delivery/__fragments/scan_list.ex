# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.ScanList do
  @moduledoc "What was heard of one parcel, the newest first, for its page (`MishkaCommerce.Delivery.TrackingEvent`)."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerceWeb.Parts.Delivery.ParcelWords

  mishka_gervaz do
    table do
      identity do
        name :commerce_parcel_scans
        route "/admin/dashboard/commerce/shipments"
        stream_name :commerce_parcel_scans
      end

      source do
        actions do
          read {:master_read, :read}
          get {:master_get, :read}
          destroy :read
        end

        preload do
          always [:done_by]
        end
      end

      columns do
        default_sort at: :desc

        column :kind do
          requires [:kind, :at, :by, :place, :words]
          label fn -> dgettext("mishka_gervaz", "What happened") end
        end
      end

      filters do
        filter :parcel, :text do
          visible false
          apply fn query, id, _state -> Ash.Query.filter(query, shipment_id == ^id) end
        end
      end

      pagination do
        type :load_more
        page_size 12
      end

      empty_state message: dgettext_noop("mishka_gervaz", "Nothing heard yet")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Stream
        template_options testid: "commerce-shipment-scans", entry: {ParcelWords, :scan}
      end
    end
  end
end
