# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Fragments.OrderTable do
  @moduledoc """
  The table of the Orders page (#26) for `MishkaCommerce.Orders.Order`: its tabs, filters, columns and what is done to many at once.
  What a tab or a filter means is `MishkaCommerce.Orders.OrderList`, and their counts, the tiles and the sum are one read
  (`MishkaCommerce.Orders.Counts`), so the page asks the same number of questions for ten orders and for a hundred thousand.

  `:mark` has no control: a ready view sets it, and the page says it over the list with a button that takes it off.

  The page of a customer and the one of a product mount it with `fixed_filters={%{customer: id}}` or `%{bought: id}`: the same
  rows with none of the filters, counts and ticks.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Catalogue.Helpers.Names
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Orders.{Counts, OrderList}
  alias MishkaCommerceWeb.Parts.Orders.{OrderMoves, OrderRow, OrderTiles, OrderWords}
  alias MishkaCommerceWeb.Templates.{Columns, Rows}
  alias MishkaGervaz.Table.Templates.Shared

  @every &__MODULE__.every_order?/1

  mishka_gervaz do
    table do
      identity do
        name :commerce_orders
        route "/admin/dashboard/commerce/orders"
        stream_name :commerce_orders
      end

      source do
        actions do
          read {:master_read, :read}
          get {:master_get, :read}
          destroy :read
        end

        preload do
          always [:lines, :step_label, :picked_up]
          master [:site]
        end
      end

      columns do
        default_sort placed_at: :desc

        column :number do
          static true

          requires [
            :number,
            :test,
            :risk,
            :risk_answered_at,
            :placed_at,
            :paid_at,
            :state,
            :stage,
            :picked_up
          ]

          label fn -> dgettext("mishka_gervaz", "Order") end
          render &OrderRow.number/1

          ui do
            width "minmax(96px,0.9fr)"
            extra %{phone: :title}
          end
        end

        column :buyer do
          static true
          requires [:customer_name, :email, :ship_to, :delivery]
          visible fn state -> not is_map_key(state.filter_values, :customer) end
          label fn -> dgettext("mishka_gervaz", "Customer") end
          render &OrderRow.buyer/1

          ui do
            width "minmax(110px,1.2fr)"
            extra %{phone: :line}
          end
        end

        column :items do
          static true
          requires [:lines, :discount_code]
          label fn -> dgettext("mishka_gervaz", "Items") end
          render &OrderRow.items/2

          ui do
            width "minmax(120px,1.6fr)"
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
            width "minmax(100px,0.7fr)"
            extra %{phone: :line}
          end
        end

        column :total do
          static true
          requires [:total_minor, :currency, :payment_way, :payment_state, :state, :site_id]
          label fn -> dgettext("mishka_gervaz", "Total") end
          render &OrderRow.total/1

          ui do
            width "minmax(90px,0.8fr)"
          end
        end

        column :payment do
          static true
          requires [:payment_state, :paid_minor, :disputed, :state]
          visible fn state -> not is_map_key(state.filter_values, :bought) end
          label fn -> dgettext("mishka_gervaz", "Payment") end
          render &OrderRow.payment/1

          ui do
            width "minmax(116px,0.8fr)"
            extra %{phone: :pill}
          end
        end

        column :parcel do
          static true
          requires [:state, :stage, :step_key, :step_label, :delivery]
          label fn -> dgettext("mishka_gervaz", "Delivery") end
          render &OrderRow.delivery/1

          ui do
            width "minmax(116px,0.8fr)"
            extra %{phone: :pill}
          end
        end
      end

      filters do
        filter :lane, :tabs do
          options fn ->
            [
              {dgettext("mishka_gervaz", "To ship"), "to_ship"},
              {dgettext("mishka_gervaz", "On hold"), "on_hold"},
              {dgettext("mishka_gervaz", "Packed"), "packed"},
              {dgettext("mishka_gervaz", "On its way"), "on_its_way"},
              {dgettext("mishka_gervaz", "Delivered"), "delivered"},
              {dgettext("mishka_gervaz", "Awaiting payment"), "awaiting"},
              {dgettext("mishka_gervaz", "Refunded or returned"), "refunded"},
              {dgettext("mishka_gervaz", "Failed or disputed"), "failed"}
            ]
          end

          include_all dgettext_noop("mishka_gervaz", "All")
          visible @every
          counts &__MODULE__.counted/2
          apply fn query, value, _state -> OrderList.narrow(query, :lane, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Status") end
          end
        end

        filter :q, :text do
          visible @every
          apply fn query, value, _state -> OrderList.narrow(query, :q, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Search") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Search a number, name, email or SKU…")
            end
          end
        end

        filter :product, :relation do
          resource MishkaCommerce.Catalogue.Product
          mode :search
          page_size 20
          load &__MODULE__.products/2
          search_field :known_as
          display_field &__MODULE__.product_name/1
          visible @every
          apply fn query, value, _state -> OrderList.narrow(query, :product, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Product") end
            placeholder fn -> dgettext("mishka_gervaz", "Every product") end
          end
        end

        filter :way, :select do
          options fn %{current_user: user} ->
            for way <- OrderList.ways(Reader.opts(user)),
                do: {OrderWords.way(way, user.site_id), way || "none"}
          end

          visible @every
          apply fn query, value, _state -> OrderList.narrow(query, :way, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Paid with") end
            prompt dgettext_noop("mishka_gervaz", "Paid any way")
          end
        end

        filter :period, :select do
          options fn ->
            [
              {dgettext("mishka_gervaz", "Placed today"), "today"},
              {dgettext("mishka_gervaz", "The last 7 days"), "week"}
            ]
          end

          visible @every

          apply fn query, value, %{current_user: user} ->
            OrderList.narrow(query, :period, value, user.site_id)
          end

          ui do
            label fn -> dgettext("mishka_gervaz", "Period") end
            prompt dgettext_noop("mishka_gervaz", "At any time")
          end
        end

        filter :mark, :select do
          options fn %{current_user: user} ->
            [
              {dgettext("mishka_gervaz", "Risk to look at"), "risk"},
              {dgettext("mishka_gervaz", "Pickup at the shop"), "pickup"},
              {dgettext("mishka_gervaz", "Test orders"), "test"}
              | for({label, key} <- OrderWords.steps(user.site_id), do: {label, "step:" <> key})
            ]
          end

          visible @every

          apply fn query, value, %{current_user: user} ->
            OrderList.narrow(query, :mark, value, user.site_id)
          end

          ui do
            label fn -> dgettext("mishka_gervaz", "Asked for") end
            prompt dgettext_noop("mishka_gervaz", "Asked for or not")
          end
        end

        filter :customer, :text do
          visible false
          apply fn query, id, _state -> Ash.Query.filter(query, customer_id == ^id) end
        end

        filter :bought, :text do
          visible false
          apply fn query, id, _state -> OrderList.narrow(query, :product, id) end
        end
      end

      bulk_actions do
        action :pack do
          handler &OrderMoves.picked_pack/2
          visible &__MODULE__.packs?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Mark as packed") end
            icon "box"
          end
        end

        action :slips do
          handler &OrderMoves.picked_slips/2
          visible @every

          ui do
            label fn -> dgettext("mishka_gervaz", "Print packing slips") end
            icon "print"
          end
        end
      end

      hooks do
        on_load fn query, %{filter_values: values, current_user: user} ->
          shown = query |> OrderList.shown(values) |> Reader.over(user.site_id)
          {:cont, shown}
        end
      end

      row do
        selectable true
        path &OrderWords.path/1
      end

      pagination do
        type :load_more
        page_size 14
      end

      realtime do
        prefix "commerce:order"
        pubsub MishkaCmsCore.PubSub
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No order yet"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No order matches"),
                  icon: "receipt"

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        mode :bidirectional
        prefix "orders"
        params [:filters, :sort, :search]
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Rows

        template_options dense: true,
                         surface: {__MODULE__, :every_order?},
                         testid: "commerce-orders",
                         quiet: [:mark],
                         label: fn -> dgettext("mishka_gervaz", "Orders") end,
                         empty_text: fn ->
                           dgettext(
                             "mishka_gervaz",
                             "An order shows here as soon as somebody buys. You can make one yourself too."
                           )
                         end,
                         clear: fn -> dgettext("mishka_gervaz", "Show every order") end,
                         more: fn -> dgettext("mishka_gervaz", "Load older orders") end,
                         min_width: 0,
                         row_label: {OrderRow, :label},
                         above: {__MODULE__, :above},
                         foot: {OrderTiles, :foot},
                         columns_place: {__MODULE__, :columns_place},
                         filters_place: {__MODULE__, :filters_place},
                         bulk_place: {__MODULE__, :bulk_place},
                         picked_note: {OrderMoves, :picked_note}
      end
    end
  end

  @doc "Whether the table is of every order, and not of one customer or one product."
  @spec every_order?(map()) :: boolean()
  def every_order?(%{filter_values: values}),
    do: not is_map_key(values, :customer) and not is_map_key(values, :bought)

  @doc "Whether the reader may mark orders as packed, and one of the ticked ones can be."
  @spec packs?(map()) :: boolean()
  def packs?(%{current_user: user} = state),
    do:
      every_order?(state) and OrderMoves.may?(user, :order_move) and
        OrderMoves.packable(state) != 0

  @doc false
  def stores?(state), do: every_order?(state) and Shared.across_tenants?(state)

  @doc "The counts of the tabs and the tiles, and what the orders the filters show were paid."
  @spec counted(Ash.Query.t(), map()) :: map()
  def counted(query, %{current_user: user} = state) do
    if every_order?(state),
      do: Map.put(Counts.of(user), "worth", Counts.worth(query, user)),
      else: %{}
  end

  @doc "The tiles, on the page of every order alone."
  @spec above(map()) :: Phoenix.LiveView.Rendered.t() | nil
  def above(%{state: state} = assigns),
    do: if(every_order?(state), do: OrderTiles.tiles(assigns), else: nil)

  @doc false
  def columns_place(state), do: place(state, "commerce:orders:columns")
  @doc false
  def filters_place(state), do: place(state, "commerce:orders:filters")
  @doc false
  def bulk_place(state), do: place(state, "commerce:orders:bulk_actions")

  defp place(state, name), do: if(every_order?(state), do: name)

  @doc "The products of the picker, with their names."
  @spec products(Ash.Query.t(), map()) :: Ash.Query.t()
  def products(query, _state), do: Ash.Query.load(query, texts: [:language, :name, :tagline])

  @doc "What a product is called in the picker."
  @spec product_name(map()) :: String.t()
  def product_name(%{texts: texts, site_id: site_id}) when is_list(texts) do
    languages = MishkaCmsCore.Runtime.Languages.site(site_id)
    Names.of(texts, languages).name || dgettext("mishka_gervaz", "No name yet")
  end
end
