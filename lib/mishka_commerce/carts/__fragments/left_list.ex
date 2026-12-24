# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Fragments.LeftList do
  @moduledoc "The list of left carts (#40): who left, with what, how far they came, and whether they can be reminded."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Carts.List
  alias MishkaCommerceWeb.Templates.Columns

  mishka_gervaz do
    table do
      identity do
        name :commerce_left_carts
        route "/admin/dashboard/commerce/carts"
        stream_name :commerce_left_carts
      end

      source do
        actions do
          read {:master_left, :left}
          get :read
          destroy :read
        end

        preload do
          always [:standing, :holds, :lines_count]
          master [:site]
        end
      end

      realtime do
        enabled true
        prefix "commerce:cart"
      end

      columns do
        default_sort left_at: :desc

        column :name do
          static true
          requires [:id, :name, :email, :standing]
          label fn -> dgettext("mishka_gervaz", "Who") end
          render &List.who/1

          ui do
            width "minmax(160px,1.4fr)"
            extra %{phone: :title}
          end
        end

        column :lines do
          static true
          requires [:units, :holds, :lines_count]
          label fn -> dgettext("mishka_gervaz", "In the cart") end
          render &List.holds/1

          ui do
            width "minmax(150px,1.5fr)"
            extra %{phone: :line}
          end
        end

        column :store do
          static true
          requires [:site_id]
          visible &MishkaGervaz.Table.Templates.Shared.across_tenants?/1
          label fn -> dgettext("mishka_gervaz", "Store") end

          ui do
            type Columns.Store
            width "100px"
            extra %{phone: :line}
          end
        end

        column :worth do
          static true
          requires [:goods_worth]
          label fn -> dgettext("mishka_gervaz", "Worth") end
          render &List.worth/1

          ui do
            width "96px"
            align :right
            extra %{phone: :aside}
          end
        end

        column :stage do
          static true
          requires [:stage]
          label fn -> dgettext("mishka_gervaz", "Stopped at") end
          render &List.stage/1

          ui do
            width "96px"
            extra %{phone: :line}
          end
        end

        column :left_at do
          static true
          requires [:left_at]
          label fn -> dgettext("mishka_gervaz", "Left") end
          render &List.ago/1

          ui do
            width "104px"
            extra %{phone: :line}
          end
        end

        column :standing do
          static true
          requires [:standing, :writes]
          label fn -> dgettext("mishka_gervaz", "State") end

          ui do
            type Columns.StatePill
            width "128px"
            extra %{kind: :left_cart, phone: :pill}
          end
        end
      end

      filters do
        filter :state, :tabs do
          options &List.state_options/0
          include_all dgettext_noop("mishka_gervaz", "All")
          apply &List.by_state/3

          ui do
            label fn -> dgettext("mishka_gervaz", "State") end
          end
        end

        filter :q, :text do
          apply &List.by_text/3

          ui do
            label fn -> dgettext("mishka_gervaz", "Search") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Search an email, a name or a product…")
            end
          end
        end

        filter :stage, :select do
          options &List.stage_options/0
          apply &List.by_stage/3

          ui do
            label fn -> dgettext("mishka_gervaz", "Stopped at") end
            prompt dgettext_noop("mishka_gervaz", "Stopped anywhere")
          end
        end
      end

      row_actions do
        actions_layout do
          width "150px"
        end

        action :remind do
          type :event
          event "remind"
          visible &List.can_remind?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Remind") end
            icon "mail"
          end
        end

        action :copy do
          type :event
          event "copy_link"
          visible &List.open?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Copy the link to this cart") end
            icon "copy"

            class "mk-b2 inline-flex size-9 cursor-pointer items-center justify-center rounded-[10px] border border-[#ecebe6] bg-white text-[#5c5a54] max-[640px]:min-w-11 [&_.lbl]:sr-only"
          end
        end

        action :remove do
          type :event
          event "remove"
          visible &List.open?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Delete this cart") end
            icon "trash"

            class "mk-b2 inline-flex size-9 cursor-pointer items-center justify-center rounded-[10px] border border-[#ecebe6] bg-white text-[#5c5a54] max-[640px]:min-w-11 [&_.lbl]:sr-only"
          end
        end
      end

      pagination do
        type :load_more
        page_size 10
        max_page_size 100

        ui do
          show_total true
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No cart was left yet"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No cart here")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Rows

        template_options dense: true,
                         min_width: 960,
                         testid: "commerce-left-carts",
                         found: &List.found/1,
                         more: &List.more/0,
                         empty_text: &List.empty_text/0
      end
    end
  end
end
