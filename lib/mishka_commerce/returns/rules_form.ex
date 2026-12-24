# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.RulesForm do
  @moduledoc """
  The return rules of a store (`MishkaCommerce.Returns.Rules`) in one form. Saving answers with what was there `before`, for the page's Undo,
  and nil when nothing changed.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Returns.Fragments.ReturnForm],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Returns.Actions.FromReturnForm
  alias MishkaCommerce.Returns.Fragments.ReturnForm
  alias MishkaCommerce.Returns.Rules
  alias MishkaCommerce.Settings

  @rules [:days, :cost | Rules.switches()]

  mishka_gervaz do
    form do
      identity do
        name :commerce_return_rules
      end

      source do
        actions do
          create :save
          read :read
        end

        access :update, false
      end

      groups do
        group :asking do
          fields [:days, :approve]

          ui do
            columns 1
          end
        end

        group :postage do
          fields [:buyer_pays, :cost]

          ui do
            columns 1
          end
        end

        group :more do
          fields [:restock, :shop, :keep, :credit]

          ui do
            columns 1
          end
        end
      end

      fields do
        field :days, :number do
          required true

          ui do
            label fn -> Rules.words(:days).title end
            description fn -> Rules.words(:days).help end
          end
        end

        field :approve, :toggle do
          ui do
            label fn -> Rules.words(:approve).title end
            description fn -> Rules.words(:approve).help end
          end
        end

        field :buyer_pays, :toggle do
          ui do
            label fn -> Rules.words(:buyer_pays).title end
            description fn -> Rules.words(:buyer_pays).help end
          end
        end

        field :cost, :number do
          visible fn state -> FormStore.value(state, :buyer_pays) == true end

          ui do
            label fn -> Rules.words(:cost).title end
            description fn -> Rules.words(:cost).help end
          end
        end

        field :restock, :toggle do
          ui do
            label fn -> Rules.words(:restock).title end
            description fn -> Rules.words(:restock).help end
          end
        end

        field :shop, :toggle do
          ui do
            label fn -> Rules.words(:shop).title end
            description fn -> Rules.words(:shop).help end
          end
        end

        field :keep, :toggle do
          ui do
            label fn -> Rules.words(:keep).title end
            description fn -> Rules.words(:keep).help end
          end
        end

        field :credit, :toggle do
          ui do
            label fn -> Rules.words(:credit).title end
            description fn -> Rules.words(:credit).help end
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
    create :save do
      description "Sets the return rules of the store."
      primary? true
      accept [:about, :store | @rules]
      manual {FromReturnForm, does: :rules}
    end
  end

  attributes do
    attribute :days, :integer, public?: true, allow_nil?: false, constraints: [min: 0, max: 365]
    attribute :cost, :integer, public?: true, constraints: [min: 0, max: 1000]
    for rule <- Rules.switches(), do: attribute(rule, :boolean, public?: true, default: false)
  end

  @doc "The rules of the store now, by the fields of the form."
  @spec now(String.t()) :: map()
  def now(site_id), do: Map.new(@rules, &{&1, Settings.get(Rules.key(&1), site_id)})
end
