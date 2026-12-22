# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Fragments.CustomerList do
  @moduledoc """
  The list of customers (#48) and the form that adds one or changes who they are.

  The words typed in the search and the order of the list are filters that hand the text to the private
  calculations of `MishkaCommerce.Buyers.Customer` (`found_by`, `by_name`), as the names and emails themselves
  can be neither filtered nor sorted by from outside. Nothing of the list goes into the address of the page.

  What an order adds (how many, how much, the last one, the group) are columns of the orders' lane.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.StoreField
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Buyers.List
  alias MishkaCommerceWeb.Shared.Search
  alias MishkaCommerceWeb.Templates.Columns

  mishka_gervaz do
    table do
      identity do
        name :commerce_customers
        route "/admin/dashboard/commerce/customers"
        stream_name :commerce_customers
      end

      source do
        actions do
          read {:master_list, :list}
          get :read
          destroy :read
        end

        preload do
          always [
            :city,
            :country,
            :takes_emails,
            :is_erased,
            :credit_minor,
            :credit_currency
          ]

          master [:site]
        end
      end

      realtime do
        enabled true
        prefix "commerce:customer"
      end

      row do
        path &List.path/1
      end

      columns do
        default_sort inserted_at: :desc

        column :name do
          requires [:local_name, :email, :blocked]
          label fn -> dgettext("mishka_gervaz", "Customer") end

          ui do
            type Columns.Person
            width "minmax(220px,1.7fr)"

            extra %{
              phone: :title,
              sub: {List, :email},
              also: :local_name,
              faded: {List, :faded?}
            }
          end
        end

        column :place do
          static true
          requires [:city, :country, :is_erased]
          label fn -> dgettext("mishka_gervaz", "Lives in") end
          render &List.place/1

          ui do
            width "minmax(130px,1fr)"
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
            width "120px"
            extra %{phone: :line}
          end
        end

        column :credit do
          static true
          requires [:credit_minor, :credit_currency]
          label fn -> dgettext("mishka_gervaz", "Store credit") end
          render &List.credit/1

          ui do
            width "110px"
            align :right
            extra %{phone: :aside}
          end
        end

        column :tagged do
          static true
          requires [:tags]
          label fn -> dgettext("mishka_gervaz", "Tags") end
          render &List.tags/1

          ui do
            width "minmax(130px,1fr)"
            extra %{phone: :pill}
          end
        end

        column :mail do
          static true
          requires [:takes_emails]
          label fn -> dgettext("mishka_gervaz", "Emails") end
          render &List.mail/1

          ui do
            width "64px"
            align :right
            extra %{phone: :pill}
          end
        end
      end

      filters do
        filter :q, :text do
          apply &Search.by/3

          ui do
            label fn -> dgettext("mishka_gervaz", "Search") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Search a name, email, city or tag…")
            end
          end
        end

        filter :mail, :select do
          options &List.mail_options/0
          apply &List.by_mail/3

          ui do
            label fn -> dgettext("mishka_gervaz", "Emails") end
            prompt dgettext_noop("mishka_gervaz", "Everyone")
          end
        end

        filter :credit, :select do
          options &List.credit_options/0
          apply &List.by_credit/3

          ui do
            label fn -> dgettext("mishka_gervaz", "Store credit") end
            prompt dgettext_noop("mishka_gervaz", "With or without")
          end
        end

        filter :order, :select do
          options &List.order_options/1
          apply &List.ordered/3

          ui do
            label fn -> dgettext("mishka_gervaz", "In order of") end
            prompt dgettext_noop("mishka_gervaz", "Newest first")
          end
        end
      end

      bulk_actions do
        action :tag do
          type :event
          handler &List.picked_to_tag/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Add a tag") end
          end
        end

        action :merge do
          type :event
          visible &List.two_picked?/1
          handler &List.picked_to_merge/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Merge the two") end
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

      empty_state message: dgettext_noop("mishka_gervaz", "No customer yet"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No customer matches")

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
                         min_width: 820,
                         testid: "commerce-customers",
                         more: &List.more/0,
                         filter_labels: true,
                         found: &List.found/1,
                         empty_text: &List.empty_text/0
      end
    end

    form do
      identity do
        name :commerce_customer
      end

      source do
        actions do
          create {:master_create, :create}
          update :update
          read :read
        end
      end

      groups do
        group :who do
          fields [
            :name,
            :email,
            :local_name,
            :phone,
            :language,
            :site_id,
            :city,
            :country,
            :tag,
            :agreed
          ]

          ui do
            columns 2
          end
        end
      end

      fields do
        field :name, :text do
          required true
          max_length 60

          ui do
            label fn -> dgettext("mishka_gervaz", "Name") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Ada Whitfield") end
          end
        end

        field :email, :text do
          required true
          max_length 120

          ui do
            label fn -> dgettext("mishka_gervaz", "Email") end
            placeholder "name@example.com"
          end
        end

        field :local_name, :text do
          show_on :update
          max_length 60

          ui do
            label fn -> dgettext("mishka_gervaz", "Name in their own script") end
          end
        end

        field :phone, :text do
          show_on :update
          max_length 32

          ui do
            label fn -> dgettext("mishka_gervaz", "Phone") end
          end
        end

        field :language, :select do
          show_on :update
          options &List.languages/1

          ui do
            placeholder fn -> dgettext("mishka_gervaz", "The store's own") end
            label fn -> dgettext("mishka_gervaz", "Language they are written to in") end
          end
        end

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
            span 2
            label &StoreField.label/0
            description fn -> dgettext("mishka_gervaz", "A customer belongs to one store.") end
          end
        end

        field :city, :text do
          virtual true
          show_on :create
          max_length 40

          ui do
            label fn -> dgettext("mishka_gervaz", "City") end
            placeholder fn -> dgettext("mishka_gervaz", "Optional") end
          end
        end

        field :country, :select do
          virtual true
          show_on :create
          mode :search
          page_size 20
          options &List.countries/0

          ui do
            label fn -> dgettext("mishka_gervaz", "Country") end
            placeholder fn -> dgettext("mishka_gervaz", "Needed with a city") end
          end
        end

        field :tag, :text do
          virtual true
          show_on :create
          max_length 24

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Tag") end
            placeholder fn -> dgettext("mishka_gervaz", "Optional, such as Market") end
          end
        end

        field :agreed, :toggle do
          virtual true
          show_on :create

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "They agreed to get emails") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Tick it only when they said yes. The date and your name are kept as proof."
              )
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
        on_error &MishkaCommerceWeb.FormTemplates.Meanwhile.on_error/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
