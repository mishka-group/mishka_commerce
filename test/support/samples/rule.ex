# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Samples.Rule do
  @moduledoc "A sample form: a wizard with ChoiceCards, RuleRows, StructFields and Review."

  use Ash.Resource,
    domain: MishkaCommerce.Samples,
    data_layer: Ash.DataLayer.Ets,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Samples.Anyone]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Resources.Changes.SealSecrets
  alias MishkaCommerce.Samples.Settings

  mishka_gervaz do
    form do
      fields do
        field :look, MishkaCommerceWeb.FieldTypes.ChoiceCards do
          options [
            %{value: "plain", label: "Plain", description: "No picture.", icon: "store"},
            %{value: "shop", label: "Shop", badge: "New", icon: "cart"},
            %{value: "gone", label: "Gone", disabled: true, icon: "x"}
          ]
        end

        field :conditions, MishkaCommerceWeb.FieldTypes.RuleRows do
          options &MishkaCommerce.Samples.conditions/1

          ui do
            extra %{most: 3, joined: "And"}
          end
        end

        field :settings, MishkaCommerceWeb.FieldTypes.StructFields do
          options &MishkaCommerce.Samples.settings/1
        end

        field :review, MishkaCommerceWeb.FieldTypes.Review do
          virtual true
        end
      end

      groups do
        group :look do
          fields [:look]
        end

        group :when do
          fields [:conditions]
        end

        group :settings do
          fields [:settings]
        end

        group :review do
          fields [:review]
        end
      end

      layout do
        mode :wizard

        step :look do
          groups [:look]

          ui do
            label "Look"
          end
        end

        step :when do
          groups [:when, :settings]

          ui do
            label "When"
          end
        end

        step :check do
          groups [:review]

          ui do
            label "Check"
          end
        end
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read, :destroy, create: [:look, :conditions, :settings]]

    update :update do
      primary? true
      accept [:look, :conditions, :settings]
      require_atomic? false
    end
  end

  changes do
    change {SealSecrets, attribute: :settings, struct: Settings}
  end

  attributes do
    uuid_primary_key :id, writable?: true
    attribute :look, :string, public?: true
    attribute :conditions, {:array, :map}, public?: true, default: []
    attribute :settings, :map, public?: true, default: %{}, sensitive?: true
  end
end
