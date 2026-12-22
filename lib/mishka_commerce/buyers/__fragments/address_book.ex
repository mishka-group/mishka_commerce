# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Fragments.AddressBook do
  @moduledoc """
  The addresses on a customer's page, the one their parcels go to first, and the form that adds or changes
  one.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Buyers.FormCustomer
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Buyers.{Lines, List}
  alias MishkaCommerceWeb.Templates.Actions.Opens
  alias MishkaCommerceWeb.Templates.Columns

  mishka_gervaz do
    table do
      identity do
        name :commerce_addresses
        route "/admin/dashboard/commerce/customers"
        stream_name :commerce_addresses
      end

      source do
        actions do
          read :read
          get :read
          destroy :destroy
        end
      end

      columns do
        default_sort default_ship: :desc

        column :line1 do
          requires [
            :line2,
            :city,
            :region,
            :postcode,
            :country,
            :default_ship,
            :default_bill
          ]

          label fn -> dgettext("mishka_gervaz", "Address") end

          ui do
            type Columns.Entry
            width "minmax(160px,1fr)"
            extra %{phone: :title, entry: {Lines, :address}}
          end
        end
      end

      filters do
        filter :customer, :text do
          visible false
          apply &FormCustomer.of/3
        end
      end

      row_actions do
        actions_layout do
          width "206px"
        end

        action :main do
          type :event
          event "address_main"
          visible fn address, _state -> not address.default_ship end

          ui do
            label fn -> dgettext("mishka_gervaz", "Send parcels here") end
            icon "home"
          end
        end

        action :change do
          type Opens
          event "address_change"
          payload fn record -> %{id: record.id, window: "commerce-customer-address-form"} end

          ui do
            label fn -> dgettext("mishka_gervaz", "Change") end
            icon "edit"
          end
        end

        action :remove do
          type :destroy

          confirm title: fn _row -> dgettext("mishka_gervaz", "Remove this address?") end,
                  body: fn _row ->
                    dgettext(
                      "mishka_gervaz",
                      "The orders that went there keep it. This cannot be taken back."
                    )
                  end,
                  tone: :danger,
                  confirm_label: fn _row -> dgettext("mishka_gervaz", "Remove") end

          ui do
            label fn -> dgettext("mishka_gervaz", "Remove") end
            icon "trash"
          end
        end
      end

      pagination do
        type :load_more
        page_size 3
        max_page_size 100

        ui do
          show_total true
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No address yet")

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.MiniRows

        template_options testid: "commerce-customer-addresses",
                         min_width: 0,
                         row_label: :city,
                         more: &List.more/0
      end
    end

    form do
      identity do
        name :commerce_address
      end

      source do
        actions do
          create :create
          update :update
          read :read
        end
      end

      groups do
        group :where do
          fields [
            :name,
            :line1,
            :line2,
            :postcode,
            :city,
            :region,
            :country,
            :phone,
            :default_ship,
            :default_bill
          ]

          ui do
            columns 2
          end
        end
      end

      fields do
        field :name, :text do
          max_length 60

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Name on the parcel") end
          end
        end

        field :line1, :text do
          max_length 120

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Street and number") end
          end
        end

        field :line2, :text do
          max_length 120

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Flat, floor or company") end
          end
        end

        field :postcode, :text do
          max_length 20

          ui do
            label fn -> dgettext("mishka_gervaz", "Postcode") end
          end
        end

        field :city, :text do
          max_length 80

          ui do
            label fn -> dgettext("mishka_gervaz", "City") end
            description fn -> dgettext("mishka_gervaz", "A street or a city is needed.") end
          end
        end

        field :region, :text do
          max_length 80

          ui do
            label fn -> dgettext("mishka_gervaz", "State or region") end
          end
        end

        field :country, :select do
          required true
          mode :search
          page_size 20
          options &List.countries/0

          ui do
            label fn -> dgettext("mishka_gervaz", "Country") end
          end
        end

        field :phone, :text do
          max_length 32

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Phone for the courier") end
          end
        end

        field :default_ship, :toggle do
          ui do
            label fn -> dgettext("mishka_gervaz", "Send parcels here") end
          end
        end

        field :default_bill, :toggle do
          ui do
            label fn -> dgettext("mishka_gervaz", "Put it on invoices") end
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit TypedPick.Submit
      end

      hooks do
        before_save &FormCustomer.put/2
        on_error &MishkaCommerceWeb.FormTemplates.Meanwhile.on_error/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
