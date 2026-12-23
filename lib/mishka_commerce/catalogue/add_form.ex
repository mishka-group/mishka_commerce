# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.AddForm do
  @moduledoc """
  Products put into a collection kept by hand: a form with no table over `MishkaCommerce.add_to_collection/3`. The page of a
  collection hands it the collection, and the page Products hands it the products that are ticked, in the form's `defaults`
  (`%{site_id: _, collection_id: _}` or `%{site_id: _, product_ids: _}`).
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Catalogue.Fragments.FormPolicies],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.Actions.IntoCollection
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Catalogue.CollectionForms

  mishka_gervaz do
    form do
      identity do
        name :commerce_collection_add
      end

      source do
        actions do
          create :add
          read :read
        end

        access :update, false
      end

      fields do
        field :collection_id, :select do
          required true
          options &CollectionForms.by_hand/1
          visible &CollectionForms.asks_which?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Collection") end
            placeholder fn -> dgettext("mishka_gervaz", "Choose a collection") end

            description fn ->
              dgettext("mishka_gervaz", "Those kept by hand. One with a rule fills itself.")
            end
          end
        end

        field :product_ids, :relation do
          required true
          visible &CollectionForms.asks_products?/1
          resource MishkaCommerce.Catalogue.Product
          mode :search_multi
          page_size 20
          load_action {:master_read, :read}
          load &CollectionForms.products/2
          search_field :known_as
          display_field &CollectionForms.product/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Products") end
            placeholder fn -> dgettext("mishka_gervaz", "Part of a name") end

            empty_text fn ->
              dgettext("mishka_gervaz", "No other product of the store fits")
            end
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit TypedPick.Submit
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
      description "Adds the products at the end, as the person who sent the form."
      primary? true
      accept [:collection_id, :product_ids]
      manual {IntoCollection, does: :products}
    end
  end

  attributes do
    attribute :product_ids, {:array, :uuid} do
      public? true
      allow_nil? false
      constraints min_length: 1, max_length: 100
    end
  end
end
