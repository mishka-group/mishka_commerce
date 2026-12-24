# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Fragments.CollectionForm do
  @moduledoc """
  The form that makes a collection (#32), and the one that changes its names and the line under them (#33). While the rules are
  filled in it says how many products fit (`MishkaCommerceWeb.Parts.Catalogue.CollectionForms`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.StoreField
  alias MishkaCommerceWeb.FieldTypes.{CustomFields, OtherLanguages, RuleRows}
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Catalogue.CollectionForms

  mishka_gervaz do
    form do
      identity do
        name :commerce_collection
      end

      source do
        actions do
          create {:master_create, :create}
          update :update
          read :read
        end
      end

      layout do
        notice :fits do
          position :before_submit
          type :info
          visible &CollectionForms.counted?/1
          content &CollectionForms.fits/1
        end
      end

      fields do
        field :site_id, :relation do
          resource MishkaCmsCore.Runtime.Site
          restricted true
          show_on :create
          required true
          display_field :name
          search_field :name
          mode :search
          readonly &StoreField.handed?/1
          load &StoreField.stores/2

          ui do
            label &StoreField.label/0

            description fn ->
              dgettext("mishka_gervaz", "A collection is of one store, as its products are.")
            end
          end
        end

        field :name, :text do
          required true
          max_length 40

          ui do
            label fn -> dgettext("mishka_gervaz", "Name") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as New this winter") end
            extra %{named: &CollectionForms.name_label/1}
          end
        end

        field :note, :textarea do
          max_length 140

          ui do
            rows 2
            label fn -> dgettext("mishka_gervaz", "Line under the name") end
            extra %{named: &CollectionForms.note_label/1}
          end
        end

        field :texts, OtherLanguages do
          options &CollectionForms.languages/1
          visible &CollectionForms.languages?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "In the other languages") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "An empty one shows the words of the main language."
              )
            end

            extra %{name: 40, note: 140}
          end
        end

        field :custom, CustomFields do
          options &CustomFields.of_collection/1
          visible &CustomFields.of_collection?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Custom fields") end
          end
        end

        field :kind, :choice_cards do
          show_on :create
          default :hand
          options &CollectionForms.kinds/0

          ui do
            label fn -> dgettext("mishka_gervaz", "How it is filled") end
          end
        end

        field :product_ids, :relation do
          virtual true
          show_on :create
          visible &CollectionForms.by_hand?/1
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
            empty_text fn -> dgettext("mishka_gervaz", "No product fits") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "You can add more later. A draft product waits in it and shows once it is live."
              )
            end
          end
        end

        field :rules, RuleRows do
          show_on :create
          visible &CollectionForms.by_rule?/1
          options &CollectionForms.fields/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Rules") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "A product is in the collection when it fits every rule. More rules can be added later."
              )
            end

            extra %{most: 8, joined: gettext_noop("And")}
          end
        end

        field :in_menu, :toggle do
          show_on :create
          default true

          ui do
            label fn -> dgettext("mishka_gervaz", "Show in the menu of the site") end

            description fn ->
              dgettext("mishka_gervaz", "Off keeps it reachable by its address.")
            end
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit CollectionForms.Submit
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
end
