# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.NewForm do
  @moduledoc """
  "New order" on the page Orders (#26): one product for a buyer who did not order it on the site. It is a form with no table of its own
  over `MishkaCommerce.Orders.Making`, sent as the person who fills it in, in the store they picked.

  The saved form has the order's id and number, `wants_link` when its buyer is to be sent a page to pay on, and `trouble` when the order
  is there and its money could not be asked for. More products are added on the page of the order.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Helpers.StoreField
  alias MishkaCommerce.Orders.Actions.FromForm
  alias MishkaCommerce.Permissions
  alias MishkaCommerceWeb.FieldTypes.Whole
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Orders.OrderForms

  mishka_gervaz do
    form do
      identity do
        name :commerce_order_new
      end

      source do
        actions do
          create :make
          read :read
        end

        access :update, false
      end

      groups do
        group :who do
          fields [:site_id, :email, :name]

          ui do
            columns 2
          end
        end

        group :what do
          fields [:variant_id, :quantity, :send]

          ui do
            columns 2
          end
        end

        group :where do
          fields [:line1, :line2, :postcode, :city, :region, :country]
          visible &OrderForms.placed?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Where the buyer gets it") end
            columns 2
          end
        end

        group :money do
          fields [:tax, :pay]

          ui do
            columns 1
          end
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
            span 2
            label &StoreField.label/0
          end
        end

        field :email, :text do
          max_length 320

          ui do
            label fn -> dgettext("mishka_gervaz", "Email of the buyer") end
            placeholder fn -> dgettext("mishka_gervaz", "name@example.com") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Optional. Leave it empty for somebody who buys in the shop."
              )
            end
          end
        end

        field :name, :text do
          max_length 200

          ui do
            label fn -> dgettext("mishka_gervaz", "Name of the buyer") end
            placeholder fn -> dgettext("mishka_gervaz", "Optional") end
          end
        end

        field :variant_id, :relation do
          required true
          resource MishkaCommerce.Catalogue.Variant
          mode :search
          page_size 20
          load_action {:master_read, :read}
          load &OrderForms.sold/2
          search_field :known_as
          display_field &OrderForms.sold_label/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Product and variant") end
            placeholder fn -> dgettext("mishka_gervaz", "Part of a name, an option or a SKU") end
            empty_text fn -> dgettext("mishka_gervaz", "No product on sale fits") end
          end
        end

        field :quantity, Whole do
          required true
          min 1
          max 999
          default 1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Quantity") end
          end
        end

        field :send, :choice_cards do
          default :handed
          options fn _state -> OrderForms.sends() end

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Delivery") end
          end
        end

        field :line1, :text do
          visible &OrderForms.sent?/1
          max_length 200

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Street and number") end
          end
        end

        field :line2, :text do
          visible &OrderForms.sent?/1
          max_length 200

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Anything else, such as a flat") end
          end
        end

        field :postcode, :text do
          visible &OrderForms.placed?/1
          max_length 20

          ui do
            label fn -> dgettext("mishka_gervaz", "Postcode") end

            description fn ->
              dgettext("mishka_gervaz", "Many tax services need it, also for what you hand over.")
            end
          end
        end

        field :city, :text do
          visible &OrderForms.sent?/1
          max_length 120

          ui do
            label fn -> dgettext("mishka_gervaz", "City") end
          end
        end

        field :region, :text do
          visible &OrderForms.placed?/1
          max_length 120

          ui do
            label fn -> dgettext("mishka_gervaz", "Region, where the country has them") end
          end
        end

        field :country, :select do
          visible &OrderForms.placed?/1
          options fn _state -> MishkaCommerce.Countries.choices() end

          ui do
            label fn -> dgettext("mishka_gervaz", "Country") end
            placeholder fn -> dgettext("mishka_gervaz", "Choose a country") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Of what you hand over, only the tax needs it. Left empty, it is the store's own."
              )
            end
          end
        end

        field :tax, :choice_cards do
          visible &OrderForms.taxed?/1
          default :service
          options fn _state -> OrderForms.taxes() end

          ui do
            label fn -> dgettext("mishka_gervaz", "Tax") end
            description &OrderForms.tax_help/1
          end
        end

        field :pay, :select do
          required true
          options &OrderForms.pays/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Paid by") end
            placeholder fn -> dgettext("mishka_gervaz", "Choose how it is paid") end
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit TypedPick.Submit
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read]

    create :make do
      description "Makes the order, as the person who sent the form."
      primary? true

      accept [
        :site_id,
        :email,
        :name,
        :variant_id,
        :quantity,
        :send,
        :line1,
        :line2,
        :postcode,
        :city,
        :region,
        :country,
        :tax,
        :pay
      ]

      manual {FromForm, does: :make}
    end
  end

  policies do
    policy always() do
      authorize_if {AccessPermissions, permissions: Permissions.names(:order_place)}
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    uuid_primary_key :id
    attribute :site_id, :uuid, public?: true
    attribute :email, :string, public?: true, sensitive?: true, constraints: [max_length: 320]
    attribute :name, :string, public?: true, sensitive?: true, constraints: [max_length: 200]
    attribute :variant_id, :uuid, public?: true, allow_nil?: false

    attribute :quantity, :integer,
      public?: true,
      allow_nil?: false,
      default: 1,
      constraints: [min: 1, max: 999]

    attribute :send, :atom do
      public? true
      default :handed
      constraints one_of: [:handed, :sent]
    end

    for name <- [:line1, :line2, :postcode, :city, :region, :country] do
      attribute name, :string, public?: true, sensitive?: true, constraints: [max_length: 200]
    end

    attribute :tax, :atom do
      public? true
      default :service
      constraints one_of: [:service, :none]
    end

    attribute :pay, :string, public?: true, allow_nil?: false, constraints: [max_length: 80]
    attribute :order_id, :uuid, writable?: false
    attribute :number, :string, writable?: false
    attribute :wants_link, :boolean, writable?: false
    attribute :trouble, :string, writable?: false
  end
end
