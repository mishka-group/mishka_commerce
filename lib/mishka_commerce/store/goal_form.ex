# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.GoalForm do
  @moduledoc """
  What a store wants to sell in a month: a form over the store's profile, with no table of its own. It saves through `:set_goal`
  of `MishkaCommerce.Store.StoreProfile`, and `MishkaCommerce.Numbers.goal/1` holds the sales of the month against it.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Store.Changes.ToProfile
  alias MishkaCommerce.Store.Preparations.FromProfile

  @most 999_999_999

  mishka_gervaz do
    form do
      identity do
        name :store_goal
      end

      source do
        actions do
          update :save
          read :read
        end

        access :create, false
      end

      fields do
        field :goal, MishkaCommerceWeb.FieldTypes.Money do
          required true

          options fn state ->
            MishkaCommerceWeb.FieldTypes.Money.options(state, min: 1, max: @most)
          end

          ui do
            label fn -> dgettext("mishka_gervaz", "Sales this month") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "With delivery and tax, less what goes back to buyers. It stays the goal of the months after."
              )
            end
          end
        end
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

  actions do
    read :read do
      description "The store's own, from its profile."
      primary? true
      prepare FromProfile
    end

    update :save do
      description "Saves it on the profile."
      primary? true
      require_atomic? false
      accept [:goal]
      manual {ToProfile, action: :set_goal}
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    attribute :id, :uuid, primary_key?: true, allow_nil?: false, public?: true
    attribute :version, :integer, public?: true, writable?: false
    attribute :currency, :string, public?: true, writable?: false

    attribute :goal, Amount do
      allow_nil? false
      public? true
      constraints min: 1, max: @most
    end
  end
end
