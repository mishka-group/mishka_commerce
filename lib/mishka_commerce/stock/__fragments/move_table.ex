# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Fragments.MoveTable do
  @moduledoc "\"What moved\" on the Stock page (#34): the log of the stock, newest first."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Stock.Log

  mishka_gervaz do
    table do
      identity do
        name :commerce_stock_moves
        route "/admin/dashboard/commerce/stock"
        stream_name :commerce_stock_moves
      end

      source do
        actions do
          read {:master_log, :log}
          get {:master_log, :log}
          destroy :read
        end

        preload do
          always [:to_place, :by, :store_time]
          master [:site]
        end
      end

      columns do
        default_sort inserted_at: :desc, id: :desc

        column :quantity do
          static true
          requires [:quantity, :kind]
          label fn -> dgettext("mishka_gervaz", "Units") end
          render &Log.quantity/1

          ui do
            width "56px"
            align :right
            extra %{phone: :aside}
          end
        end

        column :what do
          static true
          requires [:shelf, :note, :kind, :location, :to_place, :by, :site_id, :site]
          label fn -> dgettext("mishka_gervaz", "What") end
          render &Log.what/2

          ui do
            width "minmax(0,1fr)"
            extra %{phone: :title}
          end
        end

        column :kind do
          static true
          requires [:kind]
          label fn -> dgettext("mishka_gervaz", "Why") end
          render &Log.why/1

          ui do
            width "minmax(76px,auto)"
            extra %{phone: :pill}
          end
        end

        column :inserted_at do
          static true
          requires [:inserted_at, :store_time]
          label fn -> dgettext("mishka_gervaz", "When") end
          render &Log.at/1

          ui do
            width "86px"
            align :right
            extra %{phone: :pill}
          end
        end
      end

      filters do
        filter :way, :text do
          visible false
          apply &Log.of_way/3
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

      empty_state message: dgettext_noop("mishka_gervaz", "Nothing of this kind moved yet")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.MiniRows

        template_options testid: "commerce-stock-moves",
                         min_width: 0,
                         head: false,
                         dense: true,
                         more: &Log.more/0
      end
    end
  end
end
