# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.PlaceForm do
  @moduledoc """
  Where an order goes, corrected before it leaves (#27). The country stays: it decided the tax and what the delivery costs. Like
  `MishkaCommerce.Orders.ChangeForm` it only works out what the order will cost there, and the page asks with the difference.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Orders.Actions.FromForm
  alias MishkaCommerce.Orders.FormOrder
  alias MishkaCommerce.Permissions
  alias MishkaCommerceWeb.Parts.Orders.OrderForms

  mishka_gervaz do
    form do
      identity do
        name :commerce_order_place
      end

      source do
        actions do
          create :weigh
          read :read
        end

        access :update, false
      end

      groups do
        group :place do
          fields [:name, :line1, :line2, :postcode, :city, :region, :phone]

          ui do
            columns 2
          end
        end

        group :tax do
          fields [:tax]
          visible &OrderForms.asked_again?/1

          ui do
            columns 1
          end
        end
      end

      fields do
        field :name, :text do
          max_length 200

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Who gets it") end
          end
        end

        field :line1, :text do
          max_length 200

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Street and number") end
          end
        end

        field :line2, :text do
          max_length 200

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Anything else, such as a flat") end
          end
        end

        field :postcode, :text do
          max_length 20

          ui do
            label fn -> dgettext("mishka_gervaz", "Postcode") end
          end
        end

        field :city, :text do
          max_length 120

          ui do
            label fn -> dgettext("mishka_gervaz", "City") end
          end
        end

        field :region, :text do
          max_length 120

          ui do
            label fn -> dgettext("mishka_gervaz", "Region, where the country has them") end
          end
        end

        field :phone, :text do
          max_length 40

          ui do
            label fn -> dgettext("mishka_gervaz", "Phone, for the courier") end
          end
        end

        field :tax, :choice_cards do
          visible &OrderForms.asked_again?/1
          default :service
          options fn _state -> OrderForms.taxes_again() end

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Tax") end
            description &OrderForms.tax_help/1
          end
        end
      end

      hooks do
        before_save &FormOrder.put/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read]

    create :weigh do
      description "What the order would cost there. Nothing is changed."
      primary? true

      accept [
        :order_id,
        :seen,
        :country,
        :name,
        :line1,
        :line2,
        :postcode,
        :city,
        :region,
        :phone,
        :tax
      ]

      manual {FromForm, does: :place}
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
    attribute :order_id, :uuid, public?: true, allow_nil?: false
    attribute :seen, :integer, public?: true

    for name <- [:country, :name, :line1, :line2, :postcode, :city, :region, :phone] do
      attribute name, :string, public?: true, sensitive?: true, constraints: [max_length: 200]
    end

    attribute :tax, :atom do
      public? true
      default :service
      constraints one_of: [:service, :kept]
    end

    attribute :asked, :struct, writable?: false
    attribute :more, MishkaCommerce.Amount, writable?: false
  end
end
