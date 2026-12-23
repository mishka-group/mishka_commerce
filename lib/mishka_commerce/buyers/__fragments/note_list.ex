# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Fragments.NoteList do
  @moduledoc """
  The staff's notes on a customer's page, each with who wrote it and a way to take it off, and the form that
  writes one.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Buyers.FormCustomer
  alias MishkaCommerceWeb.Parts.Buyers.{Lines, List}
  alias MishkaCommerceWeb.Templates.Columns

  mishka_gervaz do
    table do
      identity do
        name :commerce_customer_notes
        route "/admin/dashboard/commerce/customers"
        stream_name :commerce_customer_notes
      end

      source do
        actions do
          read :read
          get :read
          destroy :destroy
        end

        preload do
          always [:done_by]
        end
      end

      columns do
        default_sort inserted_at: :desc

        column :text do
          requires [:done_by, :inserted_at]
          label fn -> dgettext("mishka_gervaz", "Note") end

          ui do
            type Columns.Entry
            width "minmax(110px,1fr)"
            extra %{phone: :title, entry: {Lines, :note}}
          end
        end
      end

      filters do
        filter :customer, :text do
          visible false
          apply &FormCustomer.of/3
        end
      end

      row_actions do
        actions_layout do
          width "104px"
        end

        action :remove do
          type :destroy

          confirm title: fn _row -> dgettext("mishka_gervaz", "Remove this note?") end,
                  body: fn _row -> dgettext("mishka_gervaz", "This cannot be taken back.") end,
                  tone: :danger,
                  confirm_label: fn _row -> dgettext("mishka_gervaz", "Remove") end

          ui do
            label fn -> dgettext("mishka_gervaz", "Remove") end
            icon "trash"
          end
        end
      end

      pagination do
        type :load_more
        page_size 3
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
        template MishkaCommerceWeb.Templates.MiniRows

        template_options testid: "commerce-customer-notes",
                         min_width: 0,
                         row_label: :text,
                         first: {List, :first_note},
                         more: &List.older/0
      end
    end

    form do
      identity do
        name :commerce_customer_note
      end

      source do
        actions do
          create :create
          update :create
          read :read
        end

        access :update, false
      end

      fields do
        field :text, :textarea do
          required true
          max_length 300

          ui do
            rows 4
            label fn -> dgettext("mishka_gervaz", "Note") end

            placeholder fn ->
              dgettext(
                "mishka_gervaz",
                "Such as: prefers the post office, call before delivery"
              )
            end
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
