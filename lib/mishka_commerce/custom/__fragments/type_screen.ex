# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Fragments.TypeScreen do
  @moduledoc "The record types on the page Custom fields, a card each, and the form that makes or changes one."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.TypeFields
  alias MishkaCommerceWeb.Parts.Custom.{FieldCells, FieldWords, TypeCard, TypeWords}
  alias MishkaCommerceWeb.Templates.{Actions, Gallery}

  mishka_gervaz do
    table do
      identity do
        name :commerce_record_types
        route "/admin/dashboard/commerce/fields"
        stream_name :commerce_record_types
      end

      source do
        actions do
          read :read
          get :read
          destroy :read
        end

        preload do
          always [:used]
        end
      end

      columns do
        default_sort inserted_at: :asc, id: :asc

        column :name do
          static true

          requires [
            :name,
            :key,
            :fields,
            :picked_on,
            :used,
            :archived_at,
            :inserted_at,
            :site_id
          ]

          label fn -> dgettext("mishka_gervaz", "Name") end
        end
      end

      filters do
        filter :away, :boolean do
          visible false
          apply &FieldCells.away/3
        end
      end

      row_actions do
        action :records do
          type :event
          event "type_records"
          visible &TypeWords.here?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Records") end
            icon "list"
          end
        end

        action :add_record do
          type :event
          event "record_new"
          visible &TypeWords.here?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Add a record") end
            icon "plus"
          end
        end

        action :edit do
          type Actions.Opens
          event "type_edit"
          visible &TypeWords.here?/2
          payload fn type -> %{id: type.id, window: "commerce-fields-type"} end

          ui do
            label fn -> dgettext("mishka_gervaz", "Change") end
            icon "edit"
            class FieldCells.icon_button()
          end
        end

        action :remove do
          type :event
          event "type_remove"
          visible &TypeWords.here?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Delete") end
            icon "trash"
            class FieldCells.icon_button()
          end
        end

        action :restore do
          type :event
          event "type_restore"
          visible &TypeWords.away?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Bring back") end
            icon "undo"
          end
        end
      end

      pagination do
        type :load_more
        page_size 30

        ui do
          show_total false
        end
      end

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No record type yet"), icon: "layers"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Gallery

        template_options card: TypeCard,
                         entry: {TypeWords, :entry},
                         card_width: 280,
                         gap: 12,
                         plain: true,
                         testid: "commerce-fields-types",
                         row_label: :name,
                         empty_text: &TypeWords.empty/0
      end
    end

    form do
      identity do
        name :commerce_record_type
      end

      source do
        actions do
          create {:master_add, :add}
          update :update
          read :read
        end
      end

      fields do
        field :name, :text do
          required true
          max_length 40

          ui do
            label fn -> dgettext("mishka_gervaz", "Name") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Size chart") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "The key is made from the first name, such as custom.size_chart, and never changes."
              )
            end
          end
        end

        field :fields, TypeFields do
          required true
          options &FieldWords.type_kinds/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Its fields") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Up to 12. A field you take out takes its values with it."
              )
            end
          end
        end

        field :picked_on, :multi_select do
          required true
          default ["product"]
          options &FieldWords.picker_choices/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Picked on") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Each of them gets a field with the name of the type, in its editor and in the API."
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
end
