# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Fragments.FieldScreen do
  @moduledoc """
  The custom fields on their page, `/admin/dashboard/commerce/fields`: the list of one kind of record, that of the ones put away,
  and the form that adds a field or changes one.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.{FieldTexts, Listed}
  alias MishkaCommerceWeb.Parts.Custom.{FieldCells, FieldWords}
  alias MishkaCommerceWeb.Templates.{Actions, MiniRows}

  mishka_gervaz do
    table do
      identity do
        name :commerce_fields
        route "/admin/dashboard/commerce/fields"
        stream_name :commerce_fields
      end

      source do
        actions do
          read :read
          get :read
          destroy :read
        end

        preload do
          always [:filled]
        end
      end

      columns do
        default_sort position: :asc, id: :asc

        column :name do
          static true

          requires [
            :name,
            :key,
            :needed,
            :archived_at,
            :erase_at,
            :type_id,
            :inserted_at,
            :record
          ]

          label fn -> dgettext("mishka_gervaz", "Field and key") end
          render &FieldCells.name/1

          ui do
            width "minmax(0,1.45fr)"
            extra %{phone: :title}
          end
        end

        column :kind do
          static true
          requires [:kind, :choices, :site_id]
          label fn -> dgettext("mishka_gervaz", "Kind") end
          render &FieldCells.kind/1

          ui do
            width "132px"
          end
        end

        column :places do
          static true
          requires [:places, :record]
          label fn -> dgettext("mishka_gervaz", "Where it shows") end
          render &FieldCells.places/1

          ui do
            width "minmax(0,1.7fr)"
            extra %{phone: :line}
          end
        end

        column :added_by do
          static true
          requires [:kind, :site_id]
          label fn -> dgettext("mishka_gervaz", "Added by") end
          render &FieldCells.added_by/1

          ui do
            width "124px"
          end
        end

        column :translated do
          static true
          requires [:translated, :site_id]
          label fn -> dgettext("mishka_gervaz", "Languages") end
          render &FieldCells.languages/1

          ui do
            width "minmax(0,1fr)"
          end
        end

        column :filled do
          static true
          requires [:filled, :needed]
          label fn -> dgettext("mishka_gervaz", "With a value") end
          render &FieldCells.filled/1

          ui do
            width "112px"
          end
        end
      end

      filters do
        filter :record, :text do
          visible false
          apply &FieldCells.of_record/3
        end

        filter :away, :boolean do
          visible false
          apply &FieldCells.away/3
        end
      end

      row_actions do
        actions_layout do
          width "150px"
        end

        action :up do
          type :event
          event "field_up"
          visible &FieldCells.here?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Move up") end
            icon "chevu"
            class FieldCells.icon_button()
          end
        end

        action :down do
          type :event
          event "field_down"
          visible &FieldCells.here?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Move down") end
            icon "chevd"
            class FieldCells.icon_button()
          end
        end

        action :edit do
          type Actions.Opens
          event "field_edit"
          visible &FieldCells.here?/2
          payload fn field -> %{id: field.id, window: "commerce-fields-edit"} end

          ui do
            label fn -> dgettext("mishka_gervaz", "Change") end
            icon "edit"
            class FieldCells.icon_button()
          end
        end

        action :remove do
          type :event
          event "field_remove"
          visible &FieldCells.own?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Delete") end
            icon "trash"
            class FieldCells.icon_button()
          end
        end

        action :restore do
          type :event
          event "field_restore"
          visible &FieldCells.back?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Bring back") end
            icon "undo"
          end
        end

        action :erase do
          type :event
          event "field_erase"
          visible &FieldCells.erasable?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Delete for good") end
            icon "trash"
            class FieldCells.icon_button()
          end
        end
      end

      pagination do
        type :load_more
        page_size 50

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

      empty_state message: dgettext_noop("mishka_gervaz", "No field here yet"), icon: "sliders"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MiniRows

        template_options testid: "commerce-fields",
                         min_width: 1000,
                         row_label: :name,
                         empty_text: &FieldCells.empty/0
      end
    end

    form do
      identity do
        name :commerce_field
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
          visible &FieldWords.named?/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Name") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Glaze") end
          end
        end

        field :key, :text do
          max_length 47
          show_on :create

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Key") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Made from the name, such as custom.glaze")
            end

            description &FieldWords.key_help/0
          end
        end

        field :record, :select do
          required true
          show_on :create
          options &FieldWords.record_choices/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Record") end
          end
        end

        field :kind, :select do
          required true
          show_on :create
          options &FieldWords.kind_choices/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Kind") end
          end
        end

        field :choices, Listed do
          visible &FieldWords.choice?/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Choices") end
            placeholder fn -> dgettext("mishka_gervaz", "Oat, Moss, Ink") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "A comma between them. At least two. A choice you take out stays on the records that have it."
              )
            end
          end
        end

        field :places, :multi_select do
          required true
          default ["editor", "api"]
          options &FieldWords.place_choices/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Where it shows") end
          end
        end

        field :needed, :toggle do
          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Needed") end

            description fn ->
              dgettext("mishka_gervaz", "A record cannot be saved without a value.")
            end
          end
        end

        field :translated, :toggle do
          visible &FieldWords.translates?/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Translated") end
            description &FieldWords.translated_help/1
          end
        end

        field :texts, FieldTexts do
          options &FieldWords.languages/1
          visible &FieldWords.words?/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "In the other languages") end

            description fn ->
              dgettext("mishka_gervaz", "An empty one shows the words of the main language.")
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
