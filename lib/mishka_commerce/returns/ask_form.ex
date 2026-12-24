# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.AskForm do
  @moduledoc """
  What a buyer asked to send back by phone or in the shop, written down on the page of their order: how many of each piece, why, what they
  want for it and how it comes back. The page hands over what the buyer has (`MishkaCommerceWeb.Parts.Returns.ReturnFields`).
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Returns.Fragments.ReturnForm],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Returns.Actions.FromReturnForm
  alias MishkaCommerce.Returns.Fragments.ReturnForm
  alias MishkaCommerceWeb.FieldTypes.UnitsEach
  alias MishkaCommerceWeb.Parts.Returns.ReturnFields

  mishka_gervaz do
    form do
      identity do
        name :commerce_return_ask
      end

      source do
        actions do
          create :ask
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

        group :why do
          fields [:reason, :wants, :way, :words]

          ui do
            columns 2
          end
        end
      end

      fields do
        field :units, UnitsEach do
          options &ReturnFields.pieces/1

          ui do
            label fn -> dgettext("mishka_gervaz", "What comes back") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "How many of each. Leave the others at 0."
              )
            end

            extra %{least: 0, start: 0}
          end
        end

        field :reason, :select do
          required true
          options &ReturnFields.reasons/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Why") end
            placeholder fn -> dgettext("mishka_gervaz", "Choose a reason") end
          end
        end

        field :wants, :select do
          options &ReturnFields.wishes/1

          ui do
            label fn -> dgettext("mishka_gervaz", "What the buyer gets") end
          end
        end

        field :way, :select do
          options &ReturnFields.ways/1

          ui do
            label fn -> dgettext("mishka_gervaz", "How it comes back") end
          end
        end

        field :words, :textarea do
          max_length 1000

          ui do
            label fn -> dgettext("mishka_gervaz", "In the words of the buyer") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Only if they said more."
              )
            end

            rows 3
            span 2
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
    create :ask do
      description "Writes down what the buyer asks to send back."
      primary? true
      accept [:about, :store, :units, :reason, :wants, :way, :words]
      manual {FromReturnForm, does: :ask}
    end
  end

  attributes do
    attribute :units, :map, public?: true, default: %{}
    attribute :reason, :string, public?: true, allow_nil?: false, constraints: [max_length: 80]
    attribute :wants, :string, public?: true, constraints: [max_length: 20]
    attribute :way, :string, public?: true, constraints: [max_length: 80]
    attribute :words, :string, public?: true, constraints: [max_length: 1000]
  end
end
