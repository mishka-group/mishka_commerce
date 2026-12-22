# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Fragments.SegmentList do
  @moduledoc """
  The list of segments (#50) and the form that saves one or changes what it is called. A row picks its segment: the page
  shows who is in it below. While the conditions are filled in the form says how many fit
  (`MishkaCommerceWeb.Parts.Buyers.SegmentWords`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.StoreField
  alias MishkaCommerceWeb.FieldTypes.RuleRows
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Buyers.{SegmentCells, SegmentWords}
  alias MishkaCommerceWeb.Shared.Search
  alias MishkaCommerceWeb.Templates.Columns

  mishka_gervaz do
    table do
      identity do
        name :commerce_segments
        route "/admin/dashboard/commerce/segments"
        stream_name :commerce_segments
      end

      source do
        actions do
          read {:master_read, :read}
          get :read
          destroy :destroy
        end

        preload do
          always [:standing, :discounts]
          master [:site]
        end
      end

      realtime do
        enabled true
        prefix "commerce:segment"
      end

      row do
        path &SegmentCells.path/1
      end

      columns do
        default_sort members_count: :desc, inserted_at: :desc

        column :name do
          requires [:note]
          label fn -> dgettext("mishka_gervaz", "Segment") end

          ui do
            type Columns.Lines
            width "minmax(170px,1.2fr)"
            extra %{phone: :title, sub: {SegmentCells, :note}}
          end
        end

        column :who do
          static true
          requires [:conditions, :site_id]
          label fn -> dgettext("mishka_gervaz", "Who is in it") end
          render &SegmentCells.who/1

          ui do
            width "minmax(200px,1.5fr)"
            extra %{phone: :line}
          end
        end

        column :store do
          static true
          requires [:site_id]
          visible &MishkaGervaz.Table.Templates.Shared.across_tenants?/1
          label fn -> dgettext("mishka_gervaz", "Store") end

          ui do
            type Columns.Store
            width "112px"
            extra %{phone: :line}
          end
        end

        column :now do
          static true
          requires [:standing]
          label fn -> dgettext("mishka_gervaz", "Buyers now") end
          render &SegmentCells.now/1

          ui do
            width "130px"
            extra %{phone: :aside}
          end
        end

        column :mail do
          static true
          requires [:standing]
          label fn -> dgettext("mishka_gervaz", "Agreed to email") end
          render &SegmentCells.mail/1

          ui do
            width "120px"
            extra %{phone: :line}
          end
        end

        column :used_in do
          static true
          requires [:discounts]
          label fn -> dgettext("mishka_gervaz", "Used in") end
          render &SegmentCells.used_in/1

          ui do
            width "minmax(130px,1fr)"
            extra %{phone: :line}
          end
        end
      end

      filters do
        filter :q, :text do
          apply &Search.by/3

          ui do
            label fn -> dgettext("mishka_gervaz", "Search") end
            placeholder fn -> dgettext("mishka_gervaz", "Search a segment by name…") end
          end
        end

        filter :order, :select do
          options &SegmentCells.order_options/0
          apply &SegmentCells.ordered/3

          ui do
            label fn -> dgettext("mishka_gervaz", "In order of") end
            prompt dgettext_noop("mishka_gervaz", "Largest first")
          end
        end
      end

      pagination do
        type :load_more
        page_size 12
        max_page_size 100

        ui do
          show_total true
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No segment is saved"),
                  filtered_message:
                    dgettext_noop("mishka_gervaz", "No segment is called like that")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Rows

        template_options dense: true,
                         min_width: 860,
                         testid: "commerce-segments",
                         more: &SegmentCells.more/0,
                         empty_text: &SegmentCells.empty_text/0
      end
    end

    form do
      identity do
        name :commerce_segment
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
          visible &SegmentWords.counted?/1
          content &SegmentWords.fits/1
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
              dgettext("mishka_gervaz", "A segment is of one store, as its buyers are.")
            end
          end
        end

        field :name, :text do
          required true
          max_length 40

          ui do
            label fn -> dgettext("mishka_gervaz", "Name") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Studios") end
          end
        end

        field :note, :text do
          max_length 90

          ui do
            label fn -> dgettext("mishka_gervaz", "What it is for") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as: ask them for a review") end
          end
        end

        field :conditions, RuleRows do
          required true
          show_on :create
          options &SegmentWords.fields/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Conditions") end

            description fn ->
              dgettext("mishka_gervaz", "A buyer is in the segment when all of them hold.")
            end

            extra %{most: 3, joined: gettext_noop("And")}
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit TypedPick.Submit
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
