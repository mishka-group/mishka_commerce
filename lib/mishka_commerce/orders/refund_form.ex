# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.RefundForm do
  @moduledoc """
  How much of an order goes back, and why (#27). It only reads what was typed: the page asks once more, since a refund cannot be taken
  back, and then gives it through `MishkaCommerce.give_order_money_back/3`.

  The page hands the order in the form's `defaults`, with its `currency` and what is `left`.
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
  alias MishkaCommerceWeb.FieldTypes.Money
  alias MishkaCommerceWeb.Parts.Orders.OrderForms

  mishka_gervaz do
    form do
      identity do
        name :commerce_order_refund
      end

      source do
        actions do
          create :ask
          read :read
        end

        access :update, false
      end

      groups do
        group :back do
          fields [:amount_minor, :why]

          ui do
            columns 1
          end
        end
      end

      fields do
        field :amount_minor, Money do
          required true
          options &OrderForms.refundable/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Amount") end
            description &OrderForms.left/1
          end
        end

        field :why, :text do
          max_length 200

          ui do
            label fn -> dgettext("mishka_gervaz", "Why, for your team") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as: one item arrived broken") end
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

    create :ask do
      description "What the person asks to give back."
      primary? true
      accept [:order_id, :amount_minor, :why]
      manual {FromForm, does: :refund}
    end
  end

  policies do
    policy always() do
      authorize_if {AccessPermissions, permissions: Permissions.names(:refund)}
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    uuid_primary_key :id
    attribute :order_id, :uuid, public?: true, allow_nil?: false
    attribute :amount_minor, :integer, public?: true, allow_nil?: false, constraints: [min: 1]
    attribute :why, :string, public?: true, constraints: [max_length: 200]
  end
end
