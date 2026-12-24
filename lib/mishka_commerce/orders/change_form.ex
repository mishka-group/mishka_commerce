# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.ChangeForm do
  @moduledoc """
  What is in an order and how it is sent, changed before it is packed (#27). Saving it writes nothing: it is worked out what the order will cost
  (`MishkaCommerce.Orders.Changing.bill/2`), and the page asks with the difference before it changes the order.

  The page hands the order in the form's `defaults`: its lines as `{label, id}`, their quantities, and the `version` the person looks at.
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
  alias MishkaCommerceWeb.FieldTypes.{UnitsEach, Whole}
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Orders.OrderForms

  mishka_gervaz do
    form do
      identity do
        name :commerce_order_change
      end

      source do
        actions do
          create :weigh
          read :read
        end

        access :update, false
      end

      groups do
        group :lines do
          fields [:units]

          ui do
            columns 1
          end
        end

        group :more do
          fields [:variant_id, :quantity]

          ui do
            columns 2
          end
        end

        group :way do
          fields [:delivery]
          visible &OrderForms.delivered?/1

          ui do
            columns 1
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
        field :units, UnitsEach do
          options &OrderForms.lines/1

          ui do
            label fn -> dgettext("mishka_gervaz", "How many of each") end
            description fn -> dgettext("mishka_gervaz", "0 takes a line out.") end
            extra %{least: 0}
          end
        end

        field :variant_id, :relation do
          resource MishkaCommerce.Catalogue.Variant
          mode :search
          page_size 20
          load_action {:master_read, :read}
          load &OrderForms.sold/2
          search_field :known_as
          display_field &OrderForms.sold_label/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Add a product") end
            placeholder fn -> dgettext("mishka_gervaz", "Part of a name, an option or a SKU") end
            empty_text fn -> dgettext("mishka_gervaz", "No product on sale fits") end
          end
        end

        field :quantity, Whole do
          min 1
          max 999

          ui do
            label fn -> dgettext("mishka_gervaz", "How many of it") end
          end
        end

        field :delivery, :select do
          visible &OrderForms.delivered?/1
          options &OrderForms.deliveries/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Delivery") end
            placeholder fn -> dgettext("mishka_gervaz", "As it is") end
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

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit TypedPick.Submit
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
      description "What the order would cost like that. Nothing is changed."
      primary? true
      accept [:order_id, :seen, :units, :variant_id, :quantity, :delivery, :tax]
      manual {FromForm, does: :change}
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
    attribute :units, :map, public?: true, default: %{}
    attribute :variant_id, :uuid, public?: true
    attribute :quantity, :integer, public?: true, constraints: [min: 1, max: 999]
    attribute :delivery, :string, public?: true, constraints: [max_length: 100]

    attribute :tax, :atom do
      public? true
      default :service
      constraints one_of: [:service, :kept]
    end

    attribute :asked, :struct, writable?: false
    attribute :more, MishkaCommerce.Amount, writable?: false
  end
end
