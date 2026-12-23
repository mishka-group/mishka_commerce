# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.SenderForm do
  @moduledoc """
  The form "Who the emails come from": the name, the address and the reply address of the store's mailer. They are settings of the core
  (`mailer.from_name`, `mailer.from`, `mailer.reply_to`) and hold for every email of the site, so they are saved as the person who
  presses Save and only for who may change the core's mailer.
  """

  use Ash.Resource, domain: MishkaCommerce, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Mail.Changes.SaveSender

  mishka_gervaz do
    form do
      identity do
        name :commerce_email_sender
      end

      source do
        actions do
          create :save
          read :read
        end

        access :update, false
      end

      fields do
        field :name, :text do
          required true
          max_length 40

          ui do
            label fn -> dgettext("mishka_gervaz", "Name") end
          end
        end

        field :address, :text do
          required true
          max_length 80

          ui do
            label fn -> dgettext("mishka_gervaz", "Address") end

            description fn ->
              dgettext("mishka_gervaz", "On a domain your email provider has checked.")
            end
          end
        end

        field :reply, :text do
          required true
          max_length 80

          ui do
            label fn -> dgettext("mishka_gervaz", "Replies go to") end
          end
        end
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read]

    create :save do
      description "Sets who the emails of the store come from."
      accept [:name, :address, :reply]

      for field <- [:address, :reply] do
        validate match(field, ~r/\A[^\s@<>"]+@[^\s@<>"]+\.[^\s@<>"]+\z/) do
          message dgettext_noop("errors", "This is not an email address.")
        end
      end

      validate match(:name, ~r/\A[^\r\n<>"]+\z/) do
        message dgettext_noop("errors", "A name has no line break and none of < > \".")
      end

      manual SaveSender
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    uuid_primary_key :id
    attribute :name, :string, public?: true, allow_nil?: false, constraints: [max_length: 40]
    attribute :address, :string, public?: true, allow_nil?: false, constraints: [max_length: 80]
    attribute :reply, :string, public?: true, allow_nil?: false, constraints: [max_length: 80]
    attribute :before, :term
  end
end
