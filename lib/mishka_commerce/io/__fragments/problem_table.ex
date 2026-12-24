# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Fragments.ProblemTable do
  @moduledoc "The table of the problems of a run, in the order of the lines of its file."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Io.RunCells
  alias MishkaCommerceWeb.Templates.MiniRows

  mishka_gervaz do
    table do
      identity do
        name :commerce_io_problems
        route "/admin/dashboard/commerce/io"
        stream_name :commerce_io_problems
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
        default_sort line: :asc

        column :line do
          label fn -> dgettext("mishka_gervaz", "Row") end
          static true
          render &RunCells.line/1

          ui do
            width "96px"
            extra %{phone: :title}
          end
        end

        column :words do
          label fn -> dgettext("mishka_gervaz", "What is wrong") end
          static true
          requires [:words, :column]
          render &RunCells.words/1

          ui do
            width "minmax(0,1fr)"
            extra %{phone: :line}
          end
        end
      end

      filters do
        filter :run, :text do
          visible false
          apply &RunCells.of_run/3
        end
      end

      pagination do
        type :load_more
        page_size 50
        max_page_size 100

        ui do
          show_total false
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "Nothing is wrong"), icon: "check"

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MiniRows
        template_options testid: "commerce-io-problems", min_width: 340, row_label: :line
      end
    end
  end
end
