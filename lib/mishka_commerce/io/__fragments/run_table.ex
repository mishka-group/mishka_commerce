# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Fragments.RunTable do
  @moduledoc "The table of a person's runs, the newest first (`/admin/dashboard/commerce/io`)."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Io.RunCells

  mishka_gervaz do
    table do
      identity do
        name :commerce_io_runs
        route "/admin/dashboard/commerce/io"
        stream_name :commerce_io_runs
      end

      source do
        actions do
          read {:master_read, :read}
          get {:master_read, :read}
          destroy {:read, :read}
        end
      end

      realtime do
        enabled false
      end

      columns do
        default_sort inserted_at: :desc

        column :list do
          label fn -> dgettext("mishka_gervaz", "What") end
          static true
          requires [:id, :task, :list, :file_name]
          render &RunCells.what/1

          ui do
            width "minmax(180px,1.6fr)"
            extra %{phone: :title}
          end
        end

        column :state do
          label fn -> dgettext("mishka_gervaz", "State") end
          static true
          requires [:state, :try, :wrong]
          render &RunCells.state/1

          ui do
            width "minmax(120px,0.8fr)"
            extra %{phone: :line}
          end
        end

        column :read do
          label fn -> dgettext("mishka_gervaz", "Rows") end
          static true
          requires [:task, :state, :rows, :read]
          render &RunCells.rows/1

          ui do
            width "minmax(110px,0.7fr)"
            extra %{phone: :line}
          end
        end

        column :inserted_at do
          label fn -> dgettext("mishka_gervaz", "When") end
          render &RunCells.asked/1

          ui do
            width "120px"
            extra %{phone: :aside}
          end
        end
      end

      pagination do
        type :load_more
        page_size 20
        max_page_size 50

        ui do
          show_total false
        end
      end

      empty_state message:
                    dgettext_noop(
                      "mishka_gervaz",
                      "You took nothing out and brought nothing in yet"
                    ),
                  icon: "swap"

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Rows
        template_options dense: true, min_width: 620, testid: "commerce-io-runs"
      end
    end
  end
end
