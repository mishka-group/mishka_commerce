# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.LocalForm do
  @moduledoc "The form of the store's own delivery on the Shipping page (#42): to whom, for how much and when."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.{Measure, Money, Postcodes}
  alias MishkaCommerceWeb.FormTemplates.{Chosen, TypedPick}
  alias MishkaCommerceWeb.Parts.Delivery.Fields

  mishka_gervaz do
    form do
      identity do
        name :commerce_local_delivery
      end

      source do
        actions do
          create {:master_create, :create}
          update :update
          read :read
        end
      end

      fields do
        field :by, :choice_cards do
          default :postcode
          options &Fields.areas/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "The area") end
          end
        end

        field :postcodes, Postcodes do
          visible &Fields.by_postcode?/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Postcodes") end
            placeholder "97214, 97215, 972"

            description fn ->
              dgettext(
                "mishka_gervaz",
                "A comma between them. 972 is every postcode that begins with 972. One with letters is a whole part: E1 is E1 6AN, and not E10 5AB."
              )
            end
          end
        end

        field :distance, Measure do
          visible &Fields.by_distance?/1
          options &Fields.distance/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Up to") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Measured from the address of the store, as it is in Settings."
              )
            end
          end
        end

        field :price_minor, Money do
          default 0
          options &Fields.price/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Price") end
            description fn -> dgettext("mishka_gervaz", "0 makes it free.") end
          end
        end

        field :from_minor, Money do
          default 0
          options &Fields.cart/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Smallest order") end
            description fn -> dgettext("mishka_gervaz", "0 means any order.") end
          end
        end

        field :arrives, :select do
          required true
          default :same
          options &Fields.arrives/0

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "It arrives") end
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit Chosen.Submit
      end

      hooks do
        on_error &MishkaCommerceWeb.FormTemplates.Meanwhile.on_error/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
