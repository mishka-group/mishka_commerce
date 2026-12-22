# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Fragments.PaymentNeeds do
  @moduledoc """
  "Needs you" of the Payments page: the money of a store no order has, and what a person can do with each
  (`MishkaCommerce.Pay.Payment`). The buttons only tell the page, which asks first and then runs
  `MishkaCommerce.Pay.accept/2`, `give_back/2` or `:put_away` as the person. Money that is given back stays in the list, with
  how far it is, until its provider says it is back.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Pay.NeedsRow
  alias MishkaCommerceWeb.Templates.MiniRows

  mishka_gervaz do
    table do
      identity do
        name :pay_needs_you
        route "/admin/dashboard/commerce/payments"
        stream_name :pay_needs_you
      end

      source do
        actions do
          read :needs_you
          get :read
          destroy :read
        end
      end

      columns do
        default_sort needs_since: :desc

        column :amount do
          static true
          requires [:amount, :currency, :provider, :way, :provider_created_at]
          label fn -> dgettext("mishka_gervaz", "Payment") end
          render &NeedsRow.payment/1

          ui do
            width "minmax(0,1fr)"
            extra %{phone: :title}
          end
        end

        column :needs do
          static true
          requires [:needs, :accepted_at, :given_back_at, :give_back_trouble]
          label fn -> dgettext("mishka_gervaz", "Why") end
          render &NeedsRow.why/1

          ui do
            width "minmax(0,2fr)"
            extra %{phone: :line}
          end
        end
      end

      row_actions do
        actions_layout do
          width "216px"
        end

        action :accept do
          type :event
          event "payment_accept"
          visible fn payment, _state -> NeedsRow.acceptable?(payment) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Accept") end
            icon "check"
          end
        end

        action :give_back do
          type :event
          event "payment_give_back"

          visible fn payment, state ->
            NeedsRow.returnable?(payment) and NeedsRow.may_give_back?(state.current_user)
          end

          ui do
            label fn -> dgettext("mishka_gervaz", "Give back") end
            icon "undo"
          end
        end

        action :give_back_again do
          type :event
          event "payment_give_back_again"

          visible fn payment, state ->
            NeedsRow.stuck?(payment) and NeedsRow.may_give_back?(state.current_user)
          end

          ui do
            label fn -> dgettext("mishka_gervaz", "Try again") end
            icon "refresh"
          end
        end

        action :put_away do
          type :event
          event "payment_put_away"
          visible fn payment, _state -> payment.needs == :money_gone end

          ui do
            label fn -> dgettext("mishka_gervaz", "Seen") end
            icon "check"
          end
        end
      end

      pagination do
        type :load_more
        page_size 10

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

      empty_state message: dgettext_noop("mishka_gervaz", "Every payment has its order"),
                  icon: "check"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MiniRows
      end
    end
  end
end
