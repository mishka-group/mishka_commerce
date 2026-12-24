# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.PackForm do
  @moduledoc """
  Pieces of an order put in a parcel, by hand: how many of each, the box and what the scale says. It opens with all that is left in the usual box, so for most orders it is
  one press. Fewer pieces make a parcel of a part, and the rest waits for the next.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Delivery.Fragments.ParcelForm],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Delivery.Actions.FromParcelForm
  alias MishkaCommerce.Delivery.Fragments.ParcelForm
  alias MishkaCommerceWeb.FieldTypes.{Measure, UnitsEach}
  alias MishkaCommerceWeb.Parts.Delivery.ParcelFields

  mishka_gervaz do
    form do
      identity do
        name :commerce_pack
      end

      source do
        actions do
          create :pack
          read :read
        end

        access :update, false
      end

      groups do
        group :pieces do
          fields [:units]

          ui do
            columns 1
          end
        end

        group :parcel do
          fields [:box, :weight_grams]

          ui do
            columns 2
          end
        end
      end

      fields do
        field :units, UnitsEach do
          options &ParcelFields.pieces/1

          ui do
            label fn -> dgettext("mishka_gervaz", "In this parcel") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Fewer than there are? The rest waits for the next parcel."
              )
            end

            extra %{least: 0}
          end
        end

        field :box, :select do
          options &ParcelFields.boxes_of/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Box") end
            placeholder fn -> dgettext("mishka_gervaz", "In its own wrapping") end
          end
        end

        field :weight_grams, Measure do
          options &ParcelFields.weight/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Weight") end

            description fn ->
              dgettext("mishka_gervaz", "Empty: counted from the pieces and the box.")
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
    create :pack do
      description "Packs the pieces of the form."
      primary? true
      accept [:about, :store, :units, :box, :weight_grams]
      manual {FromParcelForm, does: :pack}
    end
  end

  attributes do
    attribute :units, :map, public?: true, default: %{}
    attribute :box, :string, public?: true, constraints: [max_length: 36]
    attribute :weight_grams, :integer, public?: true, constraints: [min: 1, max: 1_000_000]
  end
end
