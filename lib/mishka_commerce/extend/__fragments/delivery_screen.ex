# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Fragments.DeliveryScreen do
  @moduledoc """
  "Deliveries" on Developers: the calls to the webhooks of a store, what each was answered, and "Send again" for one that was
  given up.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Extend.DeliveryCells
  alias MishkaCommerceWeb.Templates.MiniRows

  mishka_gervaz do
    table do
      identity do
        name :commerce_webhook_deliveries
        route "/admin/dashboard/commerce/developers"
        stream_name :commerce_webhook_deliveries
      end

      source do
        actions do
          read :read
          get :read
          destroy :read
        end

        preload do
          always [:webhook]
        end
      end

      columns do
        default_sort inserted_at: :desc, id: :desc

        column :event do
          static true
          requires [:event]
          label fn -> dgettext("mishka_gervaz", "Event") end
          render &DeliveryCells.event/1

          ui do
            width "150px"
            extra %{phone: :title}
          end
        end

        column :called do
          static true
          requires [:event, :record_id, :called, :test]
          label fn -> dgettext("mishka_gervaz", "About") end
          render &DeliveryCells.about/1

          ui do
            width "104px"
            extra %{phone: :aside}
          end
        end

        column :webhook do
          static true
          requires [:webhook_id, :webhook]
          label fn -> dgettext("mishka_gervaz", "Sent to") end
          render &DeliveryCells.to/1

          ui do
            width "minmax(0,1fr)"
            extra %{phone: :line}
          end
        end

        column :state do
          static true
          requires [:state, :status_code, :failure, :tries, :next_try_at]
          label fn -> dgettext("mishka_gervaz", "Answer") end
          render &DeliveryCells.answer/1

          ui do
            width "220px"
            extra %{phone: :pill}
          end
        end

        column :took_ms do
          static true
          requires [:took_ms, :state]
          label fn -> dgettext("mishka_gervaz", "Took") end
          render &DeliveryCells.took/1

          ui do
            width "64px"
            align :right
            extra %{phone: :pill}
          end
        end

        column :inserted_at do
          static true
          requires [:inserted_at]
          label fn -> dgettext("mishka_gervaz", "When") end
          render &DeliveryCells.at/1

          ui do
            width "96px"
            extra %{phone: :pill}
          end
        end
      end

      row_actions do
        actions_layout do
          width "112px"
        end

        action :again do
          type :event
          event "delivery_again"
          visible fn delivery, _state -> DeliveryCells.again?(delivery) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Send again") end
            icon "refresh"
          end
        end

        action :body do
          type :event
          event "delivery_body"
          visible fn delivery, _state -> not DeliveryCells.again?(delivery) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Body") end
            icon "code"
          end
        end
      end

      filters do
        filter :only, :text do
          visible false
          apply &DeliveryCells.only/3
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

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No delivery yet"), icon: "send"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MiniRows

        template_options testid: "commerce-developers-deliveries",
                         min_width: 860,
                         row_label: :event,
                         nothing: {DeliveryCells, :nothing},
                         empty_text: &DeliveryCells.empty/0,
                         more: &DeliveryCells.more/0
      end
    end
  end
end
