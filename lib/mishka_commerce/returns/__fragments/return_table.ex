# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Fragments.ReturnTable do
  @moduledoc """
  The list of the page Returns (#46) for `MishkaCommerce.Returns.Return`: what comes back, whose it is, why, what they want for it, and the
  one next thing to do. What a tab or a filter means is `MishkaCommerce.Returns.ReturnList`.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Returns.ReturnList
  alias MishkaCommerceWeb.Parts.Returns.{ReturnRow, ReturnWords}
  alias MishkaCommerceWeb.Templates.Actions.NextStep
  alias MishkaCommerceWeb.Templates.{Columns, Rows}
  alias MishkaGervaz.Table.Templates.Shared

  mishka_gervaz do
    table do
      identity do
        name :commerce_returns
        route "/admin/dashboard/commerce/returns"
        stream_name :commerce_returns
      end

      source do
        actions do
          read {:master_read, :read}
          get {:master_get, :read}
          destroy :read
        end

        preload do
          always [:lines, :about_order, :late]
          master [:site]
        end
      end

      columns do
        default_sort asked_at: :desc

        column :pieces do
          static true
          requires [:asked_at, :test, :order_id, :lines, :about_order]
          label fn -> dgettext("mishka_gervaz", "What comes back") end
          render &ReturnRow.pieces/1

          ui do
            width "minmax(170px,1.7fr)"
            extra %{phone: :title}
          end
        end

        column :buyer do
          static true
          requires [:order_id, :about_order]
          label fn -> dgettext("mishka_gervaz", "Buyer") end
          render &ReturnRow.buyer/1

          ui do
            width "minmax(110px,1fr)"
            extra %{phone: :line}
          end
        end

        column :store do
          static true
          requires [:site_id]
          visible &__MODULE__.stores?/1
          label fn -> dgettext("mishka_gervaz", "Store") end

          ui do
            type Columns.Store
            width "minmax(95px,0.65fr)"
            extra %{phone: :line}
          end
        end

        column :reason do
          static true
          requires [:reason_label, :words, :faulty]
          label fn -> dgettext("mishka_gervaz", "Why") end
          render &ReturnRow.reason/1

          ui do
            width "minmax(110px,1fr)"
            extra %{phone: :line}
          end
        end

        column :wants do
          static true
          requires [:way_back, :wants]
          label fn -> dgettext("mishka_gervaz", "Wants") end
          render &ReturnRow.wants/1

          ui do
            width "minmax(100px,0.8fr)"
            extra %{phone: :line}
          end
        end

        column :worth do
          static true
          requires [:items, :given]
          label fn -> dgettext("mishka_gervaz", "Worth") end
          render &ReturnRow.worth/1

          ui do
            width "minmax(80px,0.6fr)"
          end
        end

        column :state do
          static true
          requires [:trouble, :late, :state, :wants]
          label fn -> dgettext("mishka_gervaz", "State") end
          render &ReturnRow.state/1

          ui do
            width "minmax(130px,0.9fr)"
            extra %{phone: :pill}
          end
        end
      end

      filters do
        filter :lane, :tabs do
          default "asked"
          options &ReturnWords.tabs/0
          include_all dgettext_noop("mishka_gervaz", "All")
          counts &__MODULE__.counted/2
          apply fn query, value, _state -> ReturnList.narrow(query, :lane, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "State") end
          end
        end

        filter :q, :text do
          apply fn query, value, _state -> ReturnList.narrow(query, :q, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Search") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Search a buyer, an order or a product…")
            end
          end
        end

        filter :reason, :select do
          options &ReturnWords.reasons/1
          apply fn query, value, _state -> ReturnList.narrow(query, :reason, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Reason") end
            prompt dgettext_noop("mishka_gervaz", "Any reason")
          end
        end

        filter :wants, :select do
          options &ReturnWords.wishes/0
          apply fn query, value, _state -> ReturnList.narrow(query, :wants, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Wants") end
            prompt dgettext_noop("mishka_gervaz", "Wants anything")
          end
        end
      end

      row_actions do
        actions_layout do
          width "132px"
        end

        action :next_step do
          type NextStep
          payload &ReturnRow.next/1
        end
      end

      hooks do
        on_load fn query, %{current_user: user} ->
          {:cont, Reader.over(query, user.site_id)}
        end
      end

      row do
        path &ReturnWords.path/1
      end

      pagination do
        type :load_more
        page_size 12
      end

      realtime do
        prefix "commerce:return"
        pubsub MishkaCmsCore.PubSub
      end

      empty_state message: dgettext_noop("mishka_gervaz", "Nothing waits here"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No return here"),
                  icon: "undo"

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        mode :bidirectional
        prefix "returns"
        params [:filters, :search]
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Rows

        template_options dense: true,
                         testid: "commerce-returns",
                         min_width: 0,
                         label: fn -> dgettext("mishka_gervaz", "Returns") end,
                         empty_text: fn ->
                           dgettext(
                             "mishka_gervaz",
                             "Buyers ask from the page of their order. You can write one down on the page of an order too."
                           )
                         end,
                         clear: fn -> dgettext("mishka_gervaz", "Show every return") end,
                         more: fn -> dgettext("mishka_gervaz", "Load older returns") end,
                         row_label: {ReturnRow, :label},
                         filters_place: "commerce:returns:filters"
      end
    end
  end

  @doc false
  def stores?(state), do: Shared.across_tenants?(state)

  @doc "How many returns there are under every tab."
  @spec counted(Ash.Query.t(), map()) :: map()
  def counted(_query, %{current_user: user}), do: ReturnList.counts(user)
end
