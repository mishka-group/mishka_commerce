# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.TestAddressForm do
  @moduledoc """
  The form "Emails of test orders": the one address they go to, or none (`commerce.emails.test_address`). It has no table: `:save` writes
  the setting as the person who presses Save.
  """

  use Ash.Resource, domain: MishkaCommerce, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Mail.Changes.SaveTestAddress

  mishka_gervaz do
    form do
      identity do
        name :commerce_email_test_address
      end

      source do
        actions do
          create :save
          read :read
        end

        access :update, false
      end

      fields do
        field :address, :text do
          max_length 320

          ui do
            label fn -> dgettext("mishka_gervaz", "Address") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Leave it empty and the emails of test orders go to nobody. Their buyers never get one."
              )
            end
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
      description "Sets where the emails of test orders go."
      accept [:address]

      validate match(:address, ~r/\A[^\s@<>"]+@[^\s@<>"]+\.[^\s@<>"]+\z/) do
        where present(:address)
        message dgettext_noop("errors", "This is not an email address.")
      end

      manual SaveTestAddress
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    uuid_primary_key :id
    attribute :address, :string, public?: true, constraints: [max_length: 320]
  end
end
