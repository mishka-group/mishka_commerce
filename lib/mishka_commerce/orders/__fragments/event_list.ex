# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Fragments.EventList do
  @moduledoc """
  What happened to an order, on its page: the history as a timeline, the notes of the team as a list, and the form that writes one.
  All are rows of `MishkaCommerce.Orders.OrderEvent`: the page mounts the table with `%{order: id, about: "history"}` or `"notes"`.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Orders.FormOrder
  alias MishkaCommerceWeb.Parts.Buyers.List
  alias MishkaCommerceWeb.Parts.Orders.OrderHistory

  mishka_gervaz do
    table do
      identity do
        name :commerce_order_history
        route "/admin/dashboard/commerce/orders"
        stream_name :commerce_order_history
      end

      source do
        actions do
          read :read
          get :read
          destroy :read
        end

        preload do
          always [:done_by, :step_label]
        end
      end

      columns do
        default_sort at: :desc

        column :kind do
          requires [
            :facts,
            :done_by,
            :at,
            :words,
            :step_key,
            :from_step_key,
            :waited_seconds,
            :by
          ]

          label fn -> dgettext("mishka_gervaz", "What happened") end
        end
      end

      filters do
        filter :order, :text do
          visible false
          apply &FormOrder.of/3
        end

        filter :about, :text do
          visible false

          apply fn
            query, "notes", _state -> Ash.Query.filter(query, kind == :note)
            query, _history, _state -> Ash.Query.filter(query, kind != :note)
          end
        end
      end

      pagination do
        type :load_more
        page_size 12
        max_page_size 100

        ui do
          show_total true
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "Nothing written yet")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Stream

        template_options testid: "commerce-order-history",
                         entry: {OrderHistory, :entry},
                         more: &List.older/0
      end
    end

    form do
      identity do
        name :commerce_order_note
      end

      source do
        actions do
          create :write_note
          update :write_note
          read :read
        end

        access :update, false
      end

      fields do
        field :words, :textarea do
          required true
          max_length 400

          ui do
            rows 4
            label fn -> dgettext("mishka_gervaz", "Note") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Such as: called the buyer, they are home on Friday")
            end

            description fn ->
              dgettext("mishka_gervaz", "Write @ and the name of a colleague, and they are told.")
            end
          end
        end
      end

      hooks do
        before_save &FormOrder.put/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
