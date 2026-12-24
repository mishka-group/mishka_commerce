# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Fragments.ReturnForm do
  @moduledoc """
  What the forms of the pages Returns and One return have in common: they are kept nowhere, they ask for the permission of returns, and
  the page says in their `defaults` which store, order, return or reason they are of, so nothing a browser sends says it
  (`MishkaCommerce.Returns.Actions.FromReturnForm`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, authorizers: [Ash.Policy.Authorizer]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Permissions

  actions do
    defaults [:read]
  end

  policies do
    policy always() do
      authorize_if {AccessPermissions, permissions: Permissions.names(:return)}
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    uuid_primary_key :id
    attribute :about, :string, public?: true, constraints: [max_length: 80]
    attribute :store, :uuid, public?: true, allow_nil?: false
    attribute :before, :term, writable?: false, description: "What was there, for Undo."
    attribute :made_id, :uuid, writable?: false
  end

  @doc "A form's `before_save`: it is about what the page handed it, whatever was sent."
  @spec put(map(), map()) :: map()
  def put(%{"form" => values} = params, %{defaults: %{store: store} = defaults}),
    do: %{params | "form" => Map.merge(values, %{"about" => defaults[:about], "store" => store})}

  def put(params, _state), do: params
end
