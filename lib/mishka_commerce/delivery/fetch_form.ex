# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.FetchForm do
  @moduledoc """
  A parcel handed over at the shop: the buyer says the code of their email and the person types it. Without it, such as for a buyer who has no phone with them, the person
  says that they know who it is, and the history of the order keeps that.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Delivery.Fragments.ParcelForm],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Delivery.Actions.FromParcelForm
  alias MishkaCommerce.Delivery.Fragments.ParcelForm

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
        group :code do
          fields [:code, :known]

          ui do
            columns 1
          end
        end
      end

      fields do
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
      accept [:about, :store, :code, :known]
      manual {FromParcelForm, does: :give}
    end
  end

  attributes do
    attribute :code, :string, public?: true, sensitive?: true, constraints: [max_length: 20]
    attribute :known, :boolean, public?: true, default: false
  end
end
