# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Fragments.HistoryList do
  @moduledoc """
  "What happened" on a customer's page: the rows of `MishkaCommerce.Buyers.CustomerEvent` as a timeline.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Buyers.FormCustomer
  alias MishkaCommerceWeb.Parts.Buyers.{Lines, List}

  mishka_gervaz do
    table do
      identity do
        name :commerce_customer_history
        route "/admin/dashboard/commerce/customers"
        stream_name :commerce_customer_history
      end

      source do
        actions do
          read :read
          get :read
          destroy :read
        end

        preload do
          always [:done_by]
        end
      end

      columns do
        default_sort inserted_at: :desc

        column :kind do
          requires [:facts, :done_by, :inserted_at]
          label fn -> dgettext("mishka_gervaz", "What happened") end
        end
      end

      filters do
        filter :customer, :text do
          visible false
          apply &FormCustomer.of/3
        end
      end

      pagination do
        type :load_more
        page_size 9
        max_page_size 100

        ui do
          show_total true
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "Nothing has happened yet")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Stream

        template_options testid: "commerce-customer-history",
                         entry: {Lines, :happened},
                         more: &List.older/0
      end
    end
  end
end
