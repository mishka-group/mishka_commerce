# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.CodeForm do
  @moduledoc """
  The reminder of one left cart with a discount code in it, as a person sends it. It is kept nowhere, and the page names the cart in its `defaults`, so
  nothing a browser sends says whose it is. The codes to choose from are those that work at this moment, and it is asked again as it is sent.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Carts.Actions.SendWithCode
  alias MishkaCommerce.Permissions

  mishka_gervaz do
    form do
      identity do
        name :commerce_cart_code
      end

      source do
        actions do
          create :send
          read :read
        end

        access :update, false
      end

      groups do
        group :code do
          fields [:code]

          ui do
            columns 1
          end
        end
      end

      fields do
        field :code, :select do
          options &__MODULE__.codes/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Code") end
            placeholder fn -> dgettext("mishka_gervaz", "Choose a code") end

            description fn ->
              dgettext("mishka_gervaz", "Only codes that work at the checkout right now.")
            end
          end
        end
      end

      hooks do
        before_save &__MODULE__.put/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read]

    create :send do
      description "Sends the reminder with the code."
      primary? true
      accept [:about, :store, :code]
      manual SendWithCode
    end
  end

  policies do
    policy always() do
      authorize_if {AccessPermissions, permissions: Permissions.names(:order)}
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    uuid_primary_key :id
    attribute :about, :uuid, public?: true, allow_nil?: false
    attribute :store, :uuid, public?: true, allow_nil?: false
    attribute :code, :string, public?: true, allow_nil?: false, constraints: [max_length: 100]
  end

  @doc "What the page found to choose from."
  @spec codes(map()) :: [{String.t(), String.t()}]
  def codes(%{defaults: %{codes: codes}}), do: codes
  def codes(_state), do: []

  @doc "The form's `before_save`: it is about what the page handed it, whatever was sent."
  @spec put(map(), map()) :: map()
  def put(%{"form" => values} = params, %{defaults: %{about: about, store: store}}),
    do: %{params | "form" => Map.merge(values, %{"about" => about, "store" => store})}

  def put(params, _state), do: params
end
