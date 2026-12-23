# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.SearchRules do
  @moduledoc """
  The form "Search and filters" of the page Storefront: where the search looks, what narrows a list, and the words that mean the
  same. It has no table: `:save` writes the settings of the store, as the person who presses Save, and answers with what was there
  `before` for the page's Undo, nil when nothing changed.
  """

  use Ash.Resource, domain: MishkaCommerce, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Storefront.Changes.SaveSearchRules

  mishka_gervaz do
    form do
      identity do
        name :storefront_search_rules
      end

      source do
        actions do
          create :save
          read :read
        end

        access :update, false
      end

      fields do
        field :looks, :multi_select do
          options fn state -> state.defaults[:look_choices] || [] end

          ui do
            label fn -> dgettext("mishka_gervaz", "The search box looks at") end
            span 2
          end
        end

        field :filters, :multi_select do
          options fn state -> state.defaults[:filter_choices] || [] end

          ui do
            label fn -> dgettext("mishka_gervaz", "Filters on a list of products") end

            description fn ->
              dgettext("mishka_gervaz", "Price, stock and the options of your products.")
            end

            span 2
          end
        end

        field :same, :textarea do
          ui do
            label fn -> dgettext("mishka_gervaz", "Words that mean the same") end
            placeholder fn -> dgettext("mishka_gervaz", "mug = cup") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "One group on a line, with = between the words. A search for one of them finds all of them."
              )
            end

            rows 5
            span 2
          end
        end
      end

      groups do
        group :rules do
          fields [:looks, :filters, :same]

          ui do
            columns 2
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
    defaults [:read]

    create :save do
      description "Sets how the shop is searched and narrowed."
      accept [:looks, :filters, :same]

      validate attribute_does_not_equal(:looks, []) do
        message dgettext_noop("errors", "Pick at least one place to look.")
      end

      manual SaveSearchRules
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    uuid_primary_key :id
    attribute :looks, {:array, :string}, public?: true, default: []
    attribute :filters, {:array, :string}, public?: true, default: []
    attribute :same, :string, public?: true, constraints: [max_length: 1_500, trim?: true]
    attribute :before, :term
  end
end
