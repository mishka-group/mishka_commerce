# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.ReasonForm do
  @moduledoc """
  A reason to send something back, as the store wants it: its words, its icon, its colour and whether the store was at fault. For a reason of a
  plugin these stand over the plugin's own (`MishkaCommerce.Returns.ReasonRow`). Without one it is a new reason of the store.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Returns.Fragments.ReturnForm],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Returns.Actions.FromReturnForm
  alias MishkaCommerce.Returns.Fragments.ReturnForm
  alias MishkaCommerceWeb.FieldTypes.ChoiceCards
  alias MishkaCommerceWeb.Parts.Returns.ReturnFields

  mishka_gervaz do
    form do
      identity do
        name :commerce_return_reason
      end

      source do
        actions do
          create :say
          read :read
        end

        access :update, false
      end

      groups do
        group :reason do
          fields [:label, :icon, :colour, :faulty, :hidden]

          ui do
            columns 1
          end
        end
      end

      fields do
        field :label, :text do
          required true
          max_length 60

          ui do
            label fn -> dgettext("mishka_gervaz", "What the buyer reads") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as: it is too small") end
          end
        end

        field :icon, ChoiceCards do
          options fn _state -> ReturnFields.icons() end

          ui do
            label fn -> dgettext("mishka_gervaz", "Icon") end
          end
        end

        field :colour, :select do
          options fn _state -> ReturnFields.colours() end

          ui do
            label fn -> dgettext("mishka_gervaz", "Colour") end
            placeholder fn -> dgettext("mishka_gervaz", "The usual one") end
          end
        end

        field :faulty, :toggle do
          ui do
            label fn -> dgettext("mishka_gervaz", "The store is at fault") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Then it does not go back on the shelf, the store pays the way back, and the buyer gets the first postage too."
              )
            end
          end
        end

        field :hidden, :toggle do
          visible fn state -> state.defaults[:about] != nil end

          ui do
            label fn -> dgettext("mishka_gervaz", "Hide it from buyers") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Old returns keep it."
              )
            end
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
    create :say do
      description "Sets a reason of the store."
      primary? true
      accept [:about, :store, :label, :icon, :colour, :faulty, :hidden]
      manual {FromReturnForm, does: :reason}
    end
  end

  attributes do
    attribute :label, :string, public?: true, allow_nil?: false, constraints: [max_length: 60]
    attribute :icon, :string, public?: true, constraints: [max_length: 60]
    attribute :colour, :string, public?: true, constraints: [max_length: 7]
    attribute :faulty, :boolean, public?: true, allow_nil?: false, default: false
    attribute :hidden, :boolean, public?: true, allow_nil?: false, default: false
  end
end
