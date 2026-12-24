# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.NumberForm do
  @moduledoc """
  The courier and the number of a parcel whose label was bought somewhere else, typed by hand. A courier that is a plugin is picked, so its page is known and it is asked
  for news. Any other one is written by its name.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Delivery.Fragments.ParcelForm],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Delivery.Actions.FromParcelForm
  alias MishkaCommerce.Delivery.Fragments.ParcelForm
  alias MishkaCommerceWeb.Parts.Delivery.ParcelFields

  mishka_gervaz do
    form do
      identity do
        name :commerce_parcel_number
      end

      source do
        actions do
          create :track
          read :read
        end

        access :update, false
      end

      groups do
        group :number do
          fields [:tracking_number, :carrier, :carrier_name, :tracking_url]

          ui do
            columns 1
          end
        end
      end

      fields do
        field :tracking_number, :text do
          required true

          ui do
            label fn -> dgettext("mishka_gervaz", "Tracking number") end
            description fn -> dgettext("mishka_gervaz", "As it stands on the label.") end
          end
        end

        field :carrier, :select do
          options &ParcelFields.couriers/1
          visible &ParcelFields.couriers?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Courier") end
            placeholder fn -> dgettext("mishka_gervaz", "Another one") end
          end
        end

        field :carrier_name, :text do
          ui do
            label fn -> dgettext("mishka_gervaz", "Name of the courier") end
            description fn -> dgettext("mishka_gervaz", "The buyer reads it.") end
          end
        end

        field :tracking_url, :text do
          ui do
            label fn -> dgettext("mishka_gervaz", "Its page of this parcel") end
            placeholder "https://"

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Only if you have it. The buyer follows the parcel there."
              )
            end
          end
        end
      end

      hooks do
        before_save &ParcelForm.put/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    create :track do
      description "Keeps the number of the form."
      primary? true
      accept [:about, :store, :tracking_number, :carrier, :carrier_name, :tracking_url]
      manual {FromParcelForm, does: :track}
    end
  end

  attributes do
    attribute :tracking_number, :string,
      public?: true,
      allow_nil?: false,
      constraints: [max_length: 80]

    attribute :carrier, :string, public?: true, constraints: [max_length: 80]
    attribute :carrier_name, :string, public?: true, constraints: [max_length: 80]
    attribute :tracking_url, :string, public?: true, constraints: [max_length: 500]
  end
end
