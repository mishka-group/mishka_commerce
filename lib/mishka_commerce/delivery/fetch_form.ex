# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.FetchForm do
  @moduledoc """
  A parcel handed over at the shop: the buyer says the code of their email and the person types it. Without it, such as for a buyer who has no phone with them, the person
  says that they know who it is, and the history of the order keeps that.

  Of an order that is paid at the counter it asks whether the money is there. Who works on payments writes it down with the same press, so the
  goods and the money are one step; without it the parcel may still go, and the order stays to be paid.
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
        name :commerce_fetch
      end

      source do
        actions do
          create :give
          read :read
        end

        access :update, false
      end

      groups do
        group :money do
          fields [:money]
          visible &ParcelFields.owed?/1

          ui do
            columns 1
          end
        end

        group :code do
          fields [:code, :known]

          ui do
            columns 1
          end
        end
      end

      fields do
        field :money, :choice_cards do
          visible &ParcelFields.owed?/1
          options &ParcelFields.moneys/1

          ui do
            label fn -> dgettext("mishka_gervaz", "The money") end
          end
        end

        field :code, :text do
          ui do
            label fn -> dgettext("mishka_gervaz", "The code of the buyer") end
            description fn -> dgettext("mishka_gervaz", "Four digits, in their email.") end
            extra %{inputmode: "numeric", autocomplete: "off"}
          end
        end

        field :known, :checkbox do
          default false

          ui do
            label fn -> dgettext("mishka_gervaz", "They have no code, and I know who it is") end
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
    create :give do
      description "Hands the parcel over."
      primary? true
      accept [:about, :store, :code, :known, :money]
      manual {FromParcelForm, does: :give}
    end
  end

  attributes do
    attribute :code, :string, public?: true, sensitive?: true, constraints: [max_length: 20]
    attribute :known, :boolean, public?: true, default: false
    attribute :money, :atom, public?: true, constraints: [one_of: [:have, :later]]
  end
end
