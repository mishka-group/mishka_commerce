# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Fragments.MemberList do
  @moduledoc """
  Who is in the segment the page of the segments has picked. The page names the segment by a fixed filter
  (`fixed_filters={%{segment: id}}`), and has its members written down before it draws them.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Buyers.SegmentCells

  mishka_gervaz do
    table do
      identity do
        name :commerce_segment_members
        route "/admin/dashboard/commerce/customers"
        stream_name :commerce_segment_members
      end

      source do
        actions do
          read {:master_listed, :listed}
          get :read
          destroy :read
        end
      end

      row do
        path &SegmentCells.buyer_path/1
      end

      columns do
        default_sort inserted_at: :desc

        column :buyer do
          static true
          requires [:customer]
          label fn -> dgettext("mishka_gervaz", "Buyer") end
          render &SegmentCells.buyer/1

          ui do
            width "minmax(200px,1.6fr)"
            extra %{phone: :title}
          end
        end

        column :place do
          static true
          requires [:customer]
          label fn -> dgettext("mishka_gervaz", "Lives in") end
          render &SegmentCells.place/1

          ui do
            width "minmax(120px,1fr)"
            extra %{phone: :line}
          end
        end

        column :emails do
          static true
          requires [:customer]
          label fn -> dgettext("mishka_gervaz", "Emails") end
          render &SegmentCells.takes_mail/1

          ui do
            width "64px"
            align :right
            extra %{phone: :pill}
          end
        end
      end

      filters do
        filter :segment, :text do
          visible false
          apply &SegmentCells.of_segment/3
        end
      end

      pagination do
        type :load_more
        page_size 8
        max_page_size 100

        ui do
          show_total true
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "Nobody is in this segment right now")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.MiniRows

        template_options testid: "commerce-segment-members",
                         min_width: 0,
                         more: &SegmentCells.more/0
      end
    end
  end
end
