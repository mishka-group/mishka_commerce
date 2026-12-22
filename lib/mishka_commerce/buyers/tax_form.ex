# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.TaxForm do
  @moduledoc """
  The tax number of one customer: a form with no table of its own. The page hands the customer, the version of
  it that is on the screen and the country they live in; a number that does not have the shape of the country
  is not taken, and an empty one takes the number off.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Buyers.Fragments.FormPolicies],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Buyers.Changes.SaveTaxNumber
  alias MishkaCommerce.Buyers.TaxNumber

  mishka_gervaz do
    form do
      identity do
        name :commerce_customer_tax
      end

      source do
        actions do
          create :save
          read :read
        end

        access :update, false
      end

      fields do
        field :tax_number, :text do
          max_length 24

          ui do
            label fn -> dgettext("mishka_gervaz", "Tax number") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Leave it empty to remove the number")
            end
          end
        end
      end

      hooks do
        before_save &MishkaCommerce.Buyers.FormCustomer.put/2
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
      description "Saves the number on the customer."
      primary? true
      accept [:customer_id, :version, :country, :tax_number]

      validate fn changeset, _context ->
        number = Ash.Changeset.get_attribute(changeset, :tax_number)
        country = Ash.Changeset.get_attribute(changeset, :country)

        case is_nil(number) or is_nil(country) or TaxNumber.fits?(String.upcase(number), country) do
          true ->
            :ok

          false ->
            {:error,
             field: :tax_number,
             message:
               dgettext_noop(
                 "errors",
                 "does not look like a tax number of the customer's country"
               )}
        end
      end

      manual SaveTaxNumber
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :customer_id, :uuid, public?: true, allow_nil?: false
    attribute :version, :integer, public?: true, allow_nil?: false
    attribute :country, :string, public?: true

    attribute :tax_number, :string,
      public?: true,
      sensitive?: true,
      constraints: [max_length: 24]
  end
end
