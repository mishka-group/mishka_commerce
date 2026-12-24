# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.ParcelForm do
  @moduledoc """
  What the forms of the pages Fulfilment and One parcel have in common: they are kept nowhere, they ask for the permission of deliveries, and the page names the order or the
  parcel they are of in their `defaults`, so nothing a browser sends says whose it is (`MishkaCommerce.Delivery.Actions.FromParcelForm`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, authorizers: [Ash.Policy.Authorizer]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Permissions

  actions do
    defaults [:read]
  end

  policies do
    policy always() do
      authorize_if {AccessPermissions, permissions: Permissions.names(:delivery)}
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
    attribute :said, :string, writable?: false
    attribute :undo, :term, writable?: false
    attribute :parcel_id, :uuid, writable?: false
  end

  @doc "A form's `before_save`: it is about what the page handed it, whatever was sent."
  @spec put(map(), map()) :: map()
  def put(%{"form" => values} = params, %{defaults: %{about: about, store: store}}),
    do: %{params | "form" => Map.merge(values, %{"about" => about, "store" => store})}

  def put(params, _state), do: params
end
