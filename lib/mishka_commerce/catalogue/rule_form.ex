# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.RuleForm do
  @moduledoc """
  Rules added to a collection that fills itself: a form with no table over `MishkaCommerce.add_collection_rule/3`. The page of the
  collection hands it which one in the form's `defaults` (`%{site_id: _, collection_id: _}`).
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Catalogue.Fragments.FormPolicies],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.Actions.IntoCollection
  alias MishkaCommerceWeb.FieldTypes.RuleRows
  alias MishkaCommerceWeb.Parts.Catalogue.CollectionForms

  mishka_gervaz do
    form do
      identity do
        name :commerce_collection_rule
      end

      source do
        actions do
          create :add
          read :read
        end

        access :update, false
      end

      fields do
        field :rules, RuleRows do
          required true
          options &CollectionForms.fields/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Rules") end
            extra %{most: 7}
          end
        end
      end

      hooks do
        before_save &CollectionForms.handed/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read]

    create :add do
      description "Adds the rules, as the person who sent the form."
      primary? true
      accept [:collection_id, :rules]
      manual {IntoCollection, does: :rules}
    end
  end

  attributes do
    attribute :rules, {:array, :map} do
      public? true
      allow_nil? false
      constraints min_length: 1
    end
  end
end
