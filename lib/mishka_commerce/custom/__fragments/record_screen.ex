# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Fragments.RecordScreen do
  @moduledoc """
  The records of a record type in the drawer of the page Custom fields, and the form that adds or changes one. The page hands the
  type to the form as `type:` in its defaults.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.CustomFields
  alias MishkaCommerceWeb.Parts.Custom.{RecordCard, TypeWords}
  alias MishkaCommerceWeb.Templates.Gallery

  mishka_gervaz do
    table do
      identity do
        name :commerce_type_records
        route "/admin/dashboard/commerce/fields"
        stream_name :commerce_type_records
      end

      source do
        actions do
          read :read
          get :read
          destroy :read
        end

        preload do
          always [:type]
        end
      end

      columns do
        default_sort position: :asc, id: :asc

        column :name do
          static true
          requires [:name, :values, :archived_at, :type]
          label fn -> dgettext("mishka_gervaz", "Name") end
        end
      end

      filters do
        filter :type, :text do
          visible false
          apply &TypeWords.of_type/3
        end
      end

      row_actions do
        action :edit do
          type :event
          event "record_edit"
          visible &TypeWords.here?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Change") end
            icon "edit"
          end
        end

        action :remove do
          type :event
          event "record_remove"
          visible &TypeWords.here?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Delete") end
            icon "trash"
          end
        end

        action :restore do
          type :event
          event "record_restore"
          visible &TypeWords.away?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Bring back") end
            icon "undo"
          end
        end
      end

      pagination do
        type :load_more
        page_size 20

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

      empty_state message: dgettext_noop("mishka_gervaz", "No record yet"), icon: "layers"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Gallery

        template_options card: RecordCard,
                         entry: {TypeWords, :record},
                         columns: 1,
                         gap: 10,
                         plain: true,
                         testid: "commerce-fields-records",
                         row_label: :name,
                         empty_text: &TypeWords.no_record/0
      end
    end

    form do
      identity do
        name :commerce_type_record
      end

      source do
        actions do
          create :add
          update :update
          read :read
        end
      end

      fields do
        field :name, :text do
          required true
          max_length 40

          ui do
            label fn -> dgettext("mishka_gervaz", "Name of the record") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Mugs and cups") end
          end
        end

        field :values, CustomFields do
          options &TypeWords.boxes/1
          visible &TypeWords.boxes?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Its fields") end
          end
        end
      end

      hooks do
        before_save &TypeWords.about/2
        on_error &MishkaCommerceWeb.FormTemplates.Meanwhile.on_error/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
