# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.WayForm do
  @moduledoc """
  What the way back of one return costs its buyer, and where they print the label. The courier's own page makes the label; its address is
  pasted here, and the buyer gets it with the yes of the store.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Returns.Fragments.ReturnForm],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Returns.Actions.FromReturnForm
  alias MishkaCommerce.Returns.Fragments.ReturnForm
  alias MishkaCommerceWeb.FieldTypes.Money

  mishka_gervaz do
    form do
      identity do
        name :commerce_return_way
      end

      source do
        actions do
          create :set
          read :read
        end

        access :update, false
      end

      groups do
        group :way do
          fields [:postage, :label_url]

          ui do
            columns 1
          end
        end
      end

      fields do
        field :postage, Money do
          options &Money.options/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Postage the buyer pays") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "It is taken off what they get. Empty means your store pays it."
              )
            end
          end
        end

        field :label_url, :text do
          ui do
            label fn -> dgettext("mishka_gervaz", "Link to the return label") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "The buyer opens it and prints the label."
              )
            end

            placeholder "https://"
          end
        end
      end

      hooks do
        before_save &ReturnForm.put/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    create :set do
      description "Sets the postage and the label of a return."
      primary? true
      accept [:about, :store, :postage, :label_url]
      manual {FromReturnForm, does: :way}
    end
  end

  attributes do
    attribute :postage, Amount, public?: true, constraints: [min: 0]
    attribute :label_url, :string, public?: true, constraints: [max_length: 500]
  end
end
