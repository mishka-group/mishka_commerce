# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.ToSendTable do
  @moduledoc """
  The desk of the page Fulfilment (#44) for `MishkaCommerce.Delivery.ToSend`: a tile for each lane with how many wait in it, and the rows of one lane, each with its one next
  thing to do. The oldest payment is first in the lanes somebody works in, and the newest in the two that are done.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Delivery.ToSend
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.Parts.Delivery.{Lane, LaneRow}
  alias MishkaCommerceWeb.Templates.Actions.NextStep
  alias MishkaCommerceWeb.Templates.{Columns, Lanes}
  alias MishkaGervaz.Table.Templates.Shared

  mishka_gervaz do
    table do
      identity do
        name :commerce_fulfilment
        route "/admin/dashboard/commerce/fulfilment"
        stream_name :commerce_fulfilment
      end

      source do
        actions do
          read {:master_read, :read}
          get {:master_get, :read}
          destroy :read
        end

        preload do
          always [:to_pack, :picked_up, :weight_unit, :parcels]
          master [:site]
        end
      end

      columns do
        default_sort pack_first: :desc, paid_at: :asc_nils_last

        column :number do
          static true

          requires [
            :number,
            :placed_at,
            :paid_at,
            :pack_first,
            :state,
            :stage,
            :picked_up,
            :site_id
          ]

          label fn -> dgettext("mishka_gervaz", "Order") end
          render &LaneRow.number/1

          ui do
            width "minmax(112px,0.8fr)"
            extra %{phone: :title}
          end
        end

        column :pieces do
          static true
          requires [:to_pack]
          label fn -> dgettext("mishka_gervaz", "Items") end
          render &LaneRow.pieces/1

          ui do
            width "minmax(150px,1.6fr)"
            extra %{phone: :line}
          end
        end

        column :buyer do
          static true
          requires [:to_pack, :customer_name]
          label fn -> dgettext("mishka_gervaz", "Goes to") end
          render &LaneRow.buyer/1

          ui do
            width "minmax(120px,1.1fr)"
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

        column :parcel do
          static true

          requires [
            :to_pack,
            :parcels,
            :weight_unit,
            :state,
            :hold_reason,
            :held_for,
            :payment_state,
            :stage
          ]

          label fn -> dgettext("mishka_gervaz", "Parcel") end
          render &LaneRow.parcel/1

          ui do
            width "minmax(130px,1.1fr)"
            extra %{phone: :line}
          end
        end
      end

      filters do
        filter :lane, :tabs do
          default "pack"
          include_all false
          options &Lane.options/1
          counts &__MODULE__.counted/2

          apply fn query, lane, %{current_user: %{site_id: site_id}} ->
            __MODULE__.narrow(query, lane, site_id)
          end

          ui do
            label fn -> dgettext("mishka_gervaz", "Step") end
          end
        end

        filter :q, :text do
          apply fn query, text, _state -> __MODULE__.found(query, text) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Search") end
            placeholder fn -> dgettext("mishka_gervaz", "A number, a name, a city or a SKU…") end
          end
        end
      end

      row_actions do
        actions_layout do
          width "132px"
        end

        action :next_step do
          type NextStep
          payload &LaneRow.next/1
        end
      end

      hooks do
        on_load fn query, %{current_user: user} ->
          theirs =
            query |> Reader.over(user.site_id) |> Ash.Query.load(parcels: [:pieces, :moves])

          {:cont, theirs}
        end
      end

      row do
        path &LaneRow.path/1
      end

      pagination do
        type :load_more
        page_size 9
      end

      realtime do
        prefix "commerce:order"
        pubsub MishkaCmsCore.PubSub
      end

      empty_state message: dgettext_noop("mishka_gervaz", "Nothing waits here"),
                  filtered_message: dgettext_noop("mishka_gervaz", "Nothing waits here"),
                  icon: "check"

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        mode :bidirectional
        prefix "send"
        params [:filters, :search]
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Lanes

        template_options dense: true,
                         testid: "commerce-fulfilment",
                         lanes: :lane,
                         lane_info: {Lane, :info},
                         min_width: 0,
                         label: fn -> dgettext("mishka_gervaz", "Orders to send") end,
                         row_label: {LaneRow, :name},
                         nothing: {Lane, :nothing},
                         more: fn -> dgettext("mishka_gervaz", "Load more") end
      end
    end
  end

  @doc false
  def stores?(state), do: Shared.across_tenants?(state)

  @doc "The rows of a lane, those that need somebody the oldest first."
  @spec narrow(Ash.Query.t(), String.t(), String.t() | nil) :: Ash.Query.t()
  def narrow(query, lane, site_id) do
    if lane in ToSend.lanes() do
      narrowed = Ash.Query.filter(query, ^ToSend.in_lane(lane, site_id))

      if lane in ["road", "there"],
        do: narrowed |> Ash.Query.unset(:sort) |> Ash.Query.sort(step_since: :desc),
        else: narrowed
    else
      Ash.Query.filter(query, false)
    end
  end

  @doc "The rows with what somebody typed in their number, their buyer or a piece."
  @spec found(Ash.Query.t(), String.t()) :: Ash.Query.t()
  def found(query, text) do
    case ToSend.sought(text) do
      nil -> query
      text -> Ash.Query.filter(query, found_by(text: ^text))
    end
  end

  @doc "How many orders there are in every lane."
  @spec counted(Ash.Query.t(), map()) :: %{String.t() => non_neg_integer()}
  def counted(_query, %{current_user: user}), do: ToSend.counts(user)
end
