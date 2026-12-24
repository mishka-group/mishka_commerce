# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.EmailText do
  @moduledoc """
  The form "Change the text" of the page Emails: the heading and the text of one email in one language, with the email beside it as it
  is typed. It has no table: `:save` writes them into the store's own words (`MishkaCommerce.Mail.Templates.write/3`), as the person who
  presses Save, and answers with what was there `before`, for the page's Undo.

  Which email and which language it is comes from the page, on the server, and never from the browser.
  """

  use Ash.Resource, domain: MishkaCommerce, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Mail.Changes.SaveText
  alias MishkaCommerce.Mail.EmailTemplate
  alias MishkaCommerce.Mail.Validations.KnownBraces
  alias MishkaCommerceWeb.Parts.Emails.Cells

  mishka_gervaz do
    form do
      identity do
        name :commerce_email_text
      end

      source do
        actions do
          create :save
          read :read
        end

        access :update, false
      end

      fields do
        field :heading, :text do
          required true
          max_length EmailTemplate.heading_length()
          live_errors true

          ui do
            label fn -> dgettext("mishka_gervaz", "Heading") end
            description fn -> dgettext("mishka_gervaz", "It is the subject of the email too.") end
          end
        end

        field :text, :textarea do
          required true
          max_length EmailTemplate.text_length()
          live_errors true

          ui do
            label fn -> dgettext("mishka_gervaz", "Text") end
            description &Cells.words_help/1
            rows 6
          end
        end

        field :code, :text do
          max_length 60
          visible fn state -> state.defaults[:takes_code] == true end

          ui do
            label fn -> dgettext("mishka_gervaz", "Discount code in it") end

            description fn ->
              dgettext("mishka_gervaz", "A code of the page Discounts. Leave it empty for none.")
            end
          end
        end
      end

      groups do
        group :words do
          fields [:heading, :text, :code]
        end
      end

      hooks do
        before_save &__MODULE__.of_the_page/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Split
      end
    end
  end

  actions do
    defaults [:read]

    create :save do
      description "Writes the words of one email in one language."
      accept [:email, :language, :heading, :text, :code]
      validate KnownBraces
      manual SaveText
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    uuid_primary_key :id

    attribute :email, :string,
      public?: true,
      allow_nil?: false,
      constraints: [max_length: 80]

    attribute :language, :string,
      public?: true,
      allow_nil?: false,
      constraints: [max_length: 35]

    attribute :heading, :string, public?: true, allow_nil?: false
    attribute :text, :string, public?: true, allow_nil?: false
    attribute :code, :string, public?: true, constraints: [max_length: 60]
    attribute :before, :term
  end

  @doc false
  @spec of_the_page(map(), map()) :: map()
  def of_the_page(%{"form" => values} = params, %{defaults: %{email: email, language: language}}),
    do: %{params | "form" => Map.merge(values, %{"email" => email, "language" => language})}

  def of_the_page(params, _state), do: params
end
