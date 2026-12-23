# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Fragments.SentList do
  @moduledoc """
  The list "What was sent" of the page Emails, with "Send again", and the form "Send a test".

  Who the email went to stands there for who may see orders or customers. To anybody else the list says that an email went, and when.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Emails.LetterCells

  mishka_gervaz do
    table do
      identity do
        name :commerce_letters
        route "/admin/dashboard/commerce/emails"
        stream_name :commerce_letters
      end

      source do
        actions do
          read :read
          get :read
          destroy :read
        end
      end

      columns do
        default_sort inserted_at: :desc

        column :subject do
          label fn -> dgettext("mishka_gervaz", "Email") end
          static true
          requires [:subject, :email, :channel, :language, :trial, :test]
          render &LetterCells.email/1

          ui do
            width "minmax(180px,1.6fr)"
            extra %{phone: :title}
          end
        end

        column :to do
          label fn -> dgettext("mishka_gervaz", "To") end
          static true
          requires [:to, :name, :reason]
          render &LetterCells.to/1

          ui do
            width "minmax(150px,1.2fr)"
            extra %{phone: :line}
          end
        end

        column :state do
          label fn -> dgettext("mishka_gervaz", "State") end
          static true
          requires [:state, :reason, :detail, :opened_at]
          render &LetterCells.state/1

          ui do
            width "minmax(150px,1.3fr)"
            extra %{phone: :line}
          end
        end

        column :inserted_at do
          label fn -> dgettext("mishka_gervaz", "When") end
          render &LetterCells.at/1

          ui do
            width "120px"
            extra %{phone: :aside}
          end
        end
      end

      filters do
        filter :state, :select do
          options &LetterCells.state_options/0

          ui do
            label fn -> dgettext("mishka_gervaz", "State") end
            prompt dgettext_noop("mishka_gervaz", "All states")
          end
        end

        filter :email, :select do
          options &LetterCells.email_options/0

          ui do
            label fn -> dgettext("mishka_gervaz", "Email") end
            prompt dgettext_noop("mishka_gervaz", "All emails")
          end
        end

        filter :channel, :text do
          visible false
          apply &LetterCells.taken/3
        end
      end

      row_actions do
        actions_layout do
          width "120px"
        end

        action :again do
          type :event
          event "letter_again"
          visible &LetterCells.again?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Send again") end
            icon "send"
          end
        end
      end

      pagination do
        type :load_more
        page_size 10
        max_page_size 50

        ui do
          show_total false
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "Nothing was sent yet"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No email is like that")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Rows
        template_options dense: true, min_width: 720, testid: "commerce-letters"
      end
    end

    form do
      identity do
        name :commerce_email_trial
      end

      source do
        actions do
          create :try_out
          read :read
        end

        access :update, false
      end

      fields do
        field :email, :select do
          required true
          options fn state -> state.defaults[:email_choices] || [] end

          ui do
            label fn -> dgettext("mishka_gervaz", "Email") end
          end
        end

        field :language, :select do
          required true
          options fn state -> state.defaults[:language_choices] || [] end

          ui do
            label fn -> dgettext("mishka_gervaz", "Language") end
          end
        end
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
