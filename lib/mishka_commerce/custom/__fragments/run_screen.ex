# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Fragments.RunScreen do
  @moduledoc "The runs of one rule on the page Rules, the newest first, with \"Try again\" on one that failed."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Custom.RunCells
  alias MishkaCommerceWeb.Templates.MiniRows

  mishka_gervaz do
    table do
      identity do
        name :commerce_rule_runs
        route "/admin/dashboard/commerce/rules"
        stream_name :commerce_rule_runs
      end

      source do
        actions do
          read :read
          get :read
          destroy :system_prune
        end
      end

      columns do
        default_sort inserted_at: :desc, id: :desc

        column :called do
          static true

          requires [
            :called,
            :subject,
            :record_id,
            :variant_id,
            :event,
            :inserted_at,
            :site_id
          ]

          label fn -> dgettext("mishka_gervaz", "Ran on") end
          render &RunCells.record/1

          ui do
            width "minmax(0,1fr)"
            extra %{phone: :title}
          end
        end

        column :state do
          static true
          requires [:state, :error, :event, :site_id, :steps, :outcomes]
          label fn -> dgettext("mishka_gervaz", "How it went") end
          render &RunCells.result/1

          ui do
            width "minmax(0,1.2fr)"
            extra %{phone: :line}
          end
        end
      end

      filters do
        filter :rule, :text do
          visible false
          apply &RunCells.of_rule/3
        end
      end

      row_actions do
        actions_layout do
          width "92px"
        end

        action :again do
          type :event
          event "run_again"
          visible &RunCells.failed?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Try again") end
            icon "undo"
          end
        end
      end

      pagination do
        type :load_more
        page_size 8

        ui do
          show_total false
        end
      end

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      empty_state message: dgettext_noop("mishka_gervaz", "It has not run yet"), icon: "clock"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MiniRows
        template_options testid: "commerce-rules-runs", min_width: 420, row_label: :event
      end
    end
  end
end
