# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Fragments.DiscountList do
  @moduledoc """
  The list of discounts (#51) and the form that makes one or changes its rules (#52).

  The search asks the private calculation `found_by`, since a code can be neither filtered nor sorted by from outside. The
  tabs go by `state`, which the database works out. What the form will do is said in words before the save, with a cart
  as an example (`MishkaCommerceWeb.Parts.Offers.Words`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.StoreField
  alias MishkaCommerceWeb.FieldTypes.{Money, StructFields}
  alias MishkaCommerceWeb.FormTemplates.{Chosen, TypedPick}
  alias MishkaCommerceWeb.Parts.Catalogue.CollectionForms
  alias MishkaCommerceWeb.Parts.Offers.{Fields, List, Words}
  alias MishkaCommerceWeb.Shared.Search
  alias MishkaCommerceWeb.Templates.{Actions, Columns}

  mishka_gervaz do
    table do
      identity do
        name :commerce_discounts
        route "/admin/dashboard/commerce/discounts"
        stream_name :commerce_discounts
      end

      source do
        actions do
          read {:master_list, :list}
          get :read
          destroy :read
        end

        preload do
          always [
            :state,
            :code,
            :batch,
            :batch_count,
            :month_uses,
            :month_sales,
            :month_given,
            :segment_name,
            :for_nothing,
            :for_nobody
          ]

          master [:site, :month_in_dollars]
        end
      end

      realtime do
        enabled true
        prefix "commerce:discount"
      end

      row do
        path &List.path/1
      end

      columns do
        default_sort turn: :asc, inserted_at: :desc

        column :name do
          static true
          requires [:name, :code, :batch_count, :kind, :automatic, :state]
          label fn -> dgettext("mishka_gervaz", "Discount") end
          render &List.name/1

          ui do
            width "minmax(180px,1.5fr)"
            extra %{phone: :title}
          end
        end

        column :gives do
          static true

          requires [
            :site_id,
            :kind,
            :percent,
            :amount_minor,
            :buy_count,
            :get_count,
            :data,
            :currency,
            :cart_from_minor,
            :first_order_only,
            :once_per_customer,
            :limit_total,
            :segment_id,
            :segment_name,
            :product_ids,
            :collection_ids,
            :for_nothing,
            :for_nobody
          ]

          label fn -> dgettext("mishka_gervaz", "Gives") end
          render &List.gives/1

          ui do
            width "minmax(132px,1.4fr)"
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
            width "94px"
            extra %{phone: :line}
          end
        end

        column :used do
          static true
          requires [:uses_count, :limit_total, :starts_on, :ends_on, :state]
          label fn -> dgettext("mishka_gervaz", "Used") end
          render &List.used/1

          ui do
            width "minmax(108px,1fr)"
            extra %{phone: :line}
          end
        end

        column :sales do
          static true
          requires [:month_sales, :month_given, :month_in_dollars, :currency]
          label fn -> dgettext("mishka_gervaz", "Sales with it") end
          render &List.sales/1

          ui do
            width "84px"
            align :right
            extra %{phone: :aside}
          end
        end

        column :given do
          static true
          requires [:month_sales, :month_given, :month_in_dollars, :currency]
          label fn -> dgettext("mishka_gervaz", "Given away") end
          render &List.given/1

          ui do
            width "84px"
            align :right
            extra %{phone: :hide}
          end
        end

        column :state do
          static true
          label fn -> dgettext("mishka_gervaz", "State") end

          ui do
            type Columns.StatePill
            width "98px"
            extra %{kind: :discount, phone: :pill}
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
          apply &Search.by/3

          ui do
            label fn -> dgettext("mishka_gervaz", "Search") end
            placeholder fn -> dgettext("mishka_gervaz", "Search a code or a name…") end
          end
        end

        filter :how, :select do
          options &List.how_options/0
          apply &List.by_how/3

          ui do
            label fn -> dgettext("mishka_gervaz", "How a buyer gets it") end
            prompt dgettext_noop("mishka_gervaz", "Code or automatic")
          end
        end

        filter :kind, :select do
          options &List.kind_options/0
          apply &List.by_kind/3

          ui do
            label fn -> dgettext("mishka_gervaz", "What it gives") end
            prompt dgettext_noop("mishka_gervaz", "Gives anything")
          end
        end

        filter :order, :select do
          options &List.order_options/0
          apply &List.ordered/3

          ui do
            label fn -> dgettext("mishka_gervaz", "In order of") end
            prompt dgettext_noop("mishka_gervaz", "Running first")
          end
        end
      end

      row_actions do
        actions_layout do
          width "150px"
        end

        action :mend do
          type Actions.Opens
          event "mend"
          payload fn discount -> %{id: discount.id, window: "commerce-discount-edit"} end
          visible &List.gone?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Edit") end
            icon "edit"
          end
        end

        action :copy do
          type :event
          event "copy_code"
          visible &List.has_code?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Copy the code") end
            icon "copy"

            class "mk-b2 inline-flex size-9 cursor-pointer items-center justify-center rounded-[10px] border border-[#ecebe6] bg-white text-[#5c5a54] max-[640px]:min-w-11 [&_.lbl]:sr-only"
          end
        end

        action :pause do
          type :event
          event "pause"
          visible &List.runs?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Pause") end
            icon "pause"
          end
        end

        action :resume do
          type :event
          event "resume"
          visible &List.paused?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Resume") end
            icon "play"
          end
        end

        action :start do
          type :event
          event "start"
          visible &List.waits?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Start now") end
            icon "play"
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

      empty_state message: dgettext_noop("mishka_gervaz", "No discount yet"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No discount here")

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
                         min_width: 948,
                         testid: "commerce-discounts",
                         found: &List.found/1,
                         more: &List.more/0,
                         empty_text: &List.empty_text/0
      end
    end

    form do
      identity do
        name :commerce_discount
      end

      source do
        actions do
          create {:master_create, :create}
          update :update
          read :read
        end
      end

      layout do
        notice :does do
          position :before_submit
          type :info
          visible &Words.ready?/1
          content &Words.does/1
        end
      end

      groups do
        group :what do
          fields [
            :site_id,
            :name,
            :automatic,
            :code,
            :new_code,
            :kind,
            :amount_minor,
            :buy_count,
            :get_count,
            :percent,
            :data
          ]

          ui do
            columns 2
            label fn -> dgettext("mishka_gervaz", "What it gives") end
          end
        end

        group :who do
          fields [
            :cart_from_minor,
            :segment_id,
            :for_everybody,
            :collection_ids,
            :product_ids,
            :for_everything,
            :limit_total,
            :first_order_only,
            :once_per_customer,
            :together
          ]

          ui do
            columns 2
            label fn -> dgettext("mishka_gervaz", "Who can use it") end
          end
        end

        group :days do
          fields [:start, :starts_on, :ends_on]

          ui do
            columns 2
            label fn -> dgettext("mishka_gervaz", "When it runs") end
          end
        end
      end

      fields do
        field :site_id, :relation do
          resource MishkaCmsCore.Runtime.Site
          restricted true
          show_on :create
          required true
          display_field :name
          search_field :name
          mode :search
          readonly &StoreField.handed?/1
          load &StoreField.stores/2

          ui do
            span 2
            label &StoreField.label/0

            description fn ->
              dgettext("mishka_gervaz", "The code works at the checkout of this store only.")
            end
          end
        end

        field :name, :text do
          required true
          max_length 60

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Name, for your team") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Such as 10% off for newsletter readers")
            end
          end
        end

        field :automatic, :choice_cards do
          show_on :create
          default false
          options &Fields.how/0

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "How a buyer gets it") end
          end
        end

        field :code, :text do
          virtual true
          show_on :create
          max_length 20
          visible &Fields.by_code?/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Code") end
            placeholder "SPRING10"

            description fn ->
              dgettext(
                "mishka_gervaz",
                "3 to 20 letters and digits, with no spaces. Anybody can guess a code like SUMMER10 or pass it on, so treat it as public. For an offer that is meant for few, leave this empty and we make a code nobody can guess, or pick a segment below."
              )
            end
          end
        end

        field :new_code, :text do
          virtual true
          show_on :update
          max_length 20
          visible &Fields.draft_with_code?/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Another code") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "3 to 20 letters and digits, with no spaces. Leave it empty to keep the code it has. Once it starts, the code stays."
              )
            end
          end
        end

        field :kind, :select do
          show_on :create
          required true
          default "percent"
          options &Fields.kinds/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "What it gives") end
          end
        end

        field :amount_minor, Money do
          visible &Fields.amount?/1
          options &Fields.amount/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Amount") end
          end
        end

        field :buy_count, :number do
          min 1
          max 100
          visible &Fields.buy_get?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Items bought at full price") end
            placeholder "2"
          end
        end

        field :get_count, :number do
          min 1
          max 100
          visible &Fields.buy_get?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Items then cheaper") end
            placeholder "1"

            description fn ->
              dgettext("mishka_gervaz", "The cheapest ones in the cart.")
            end
          end
        end

        field :percent, :number do
          default 10
          min 1
          max 100
          visible &Fields.percent?/1

          ui do
            label &Fields.percent_label/0

            description &Fields.percent_help/1
          end
        end

        field :data, StructFields do
          visible &Fields.plugin?/1
          options &Fields.plugin/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Its own settings") end
          end
        end

        field :cart_from_minor, Money do
          options &Fields.cart_from/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Cart from, 0 for any cart") end

            description fn ->
              dgettext("mishka_gervaz", "What the items cost together, before any discount.")
            end
          end
        end

        field :collection_ids, :multi_select do
          options &Fields.collections/1
          visible &Fields.collections?/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Only for these collections") end

            description &Fields.collections_help/1
          end
        end

        field :product_ids, :relation do
          resource MishkaCommerce.Catalogue.Product
          mode :search_multi
          page_size 20
          load_action {:master_read, :read}
          load &CollectionForms.products/2
          visible &Fields.picks?/1
          search_field :known_as
          display_field &CollectionForms.product/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Only for these products") end
            placeholder fn -> dgettext("mishka_gervaz", "Part of a name") end
            empty_text fn -> dgettext("mishka_gervaz", "No product fits") end
          end
        end

        field :for_everything, :toggle do
          virtual true
          show_on :update
          default false
          visible &Fields.lost_what?/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "For everything you sell") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "What it was for is deleted, so it gives nothing now. Turn this on to give it on every product."
              )
            end
          end
        end

        field :for_everybody, :toggle do
          virtual true
          show_on :update
          default false
          visible &Fields.lost_who?/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "For every buyer") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Its segment is deleted, so nobody gets it now. Turn this on to give it to every buyer."
              )
            end
          end
        end

        field :segment_id, :select do
          options &Fields.segments/1

          ui do
            label fn -> dgettext("mishka_gervaz", "For") end
            placeholder fn -> dgettext("mishka_gervaz", "Every buyer") end

            description fn ->
              dgettext("mishka_gervaz", "Every buyer, or one of the segments of this store.")
            end
          end
        end

        field :limit_total, :number do
          min 0
          max 100_000

          ui do
            label fn -> dgettext("mishka_gervaz", "Uses in all, 0 for no limit") end
            placeholder "0"
          end
        end

        field :first_order_only, :toggle do
          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Only on a first order") end

            description fn ->
              dgettext("mishka_gervaz", "A buyer who ordered before does not get it.")
            end
          end
        end

        field :once_per_customer, :toggle do
          default true

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Once for each buyer") end

            description fn ->
              dgettext("mishka_gervaz", "Counted by the email of the buyer.")
            end
          end
        end

        field :together, :choice_cards do
          default :none
          options &Fields.together/0

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Can be used together with") end
          end
        end

        field :start, :select do
          virtual true
          show_on :create
          default :now
          options &Fields.starts/0

          ui do
            label fn -> dgettext("mishka_gervaz", "Start") end
          end
        end

        field :starts_on, :date do
          visible &Fields.day_asked?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Starts") end

            description fn ->
              dgettext("mishka_gervaz", "It starts at midnight in the time zone of the store.")
            end
          end
        end

        field :ends_on, :date do
          min &Fields.first_end/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Ends, empty for no end") end

            description fn ->
              dgettext("mishka_gervaz", "It ends at midnight after this day.")
            end
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit Chosen.Submit
      end

      hooks do
        on_error &MishkaCommerceWeb.FormTemplates.Meanwhile.on_error/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
