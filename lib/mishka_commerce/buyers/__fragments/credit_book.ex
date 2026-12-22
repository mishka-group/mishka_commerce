# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Fragments.CreditBook do
  @moduledoc """
  The lines of a customer's store credit on their page, and the form that gives or takes some by hand. The page
  names the customer (`MishkaCommerce.Buyers.FormCustomer`), so no field of the form does.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Buyers.FormCustomer
  alias MishkaCommerceWeb.Parts.Buyers.{Lines, List}
  alias MishkaCommerceWeb.Templates.Columns

  mishka_gervaz do
    table do
      identity do
        name :commerce_store_credit
        route "/admin/dashboard/commerce/customers"
        stream_name :commerce_store_credit
      end

      source do
        actions do
          read :read
          get :read
          destroy :read
        end

        preload do
          always [:done_by, :store_time]
        end
      end

      columns do
        default_sort inserted_at: :desc

        column :kind do
          requires [:source, :reason, :amount_minor, :done_by]
          label fn -> dgettext("mishka_gervaz", "What it was") end

          ui do
            type Columns.Entry
            width "minmax(180px,1fr)"
            extra %{phone: :title, entry: {Lines, :credit}}
          end
        end

        column :amount_minor do
          requires [:currency]
          label fn -> dgettext("mishka_gervaz", "Amount") end
          format fn _state, line, _minor -> Lines.credit_money(line) end

          ui do
            type Columns.Change
            width "110px"
            align :right
            extra %{phone: :aside, at: :store_time}
          end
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
        page_size 4
        max_page_size 100

        ui do
          show_total true
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No store credit so far")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.MiniRows

        template_options testid: "commerce-customer-credit-lines",
                         min_width: 0,
                         more: &List.older/0
      end
    end

    form do
      identity do
        name :commerce_store_credit
      end

      source do
        actions do
          create :by_hand
          update :by_hand
          read :read
        end

        access :update, false
      end

      fields do
        field :way, :segmented do
          virtual true
          default :add
          options &List.credit_ways/0

          ui do
            label fn -> dgettext("mishka_gervaz", "What to do") end
          end
        end

        field :amount, MishkaCommerceWeb.FieldTypes.Money do
          virtual true
          required true
          options fn state -> MishkaCommerceWeb.FieldTypes.Money.options(state, min: 1) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Amount") end

            description fn ->
              dgettext("mishka_gervaz", "To correct it, change the credit again.")
            end
          end
        end

        field :source, :select do
          default :gesture
          options &List.credit_sources/0
          visible &List.adds_credit?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Where it comes from") end
          end
        end

        field :reason, :text do
          required true
          max_length 120

          ui do
            label fn -> dgettext("mishka_gervaz", "Reason, for your team and the history") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as: sorry for the late parcel") end
          end
        end
      end

      hooks do
        before_save &FormCustomer.put/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
