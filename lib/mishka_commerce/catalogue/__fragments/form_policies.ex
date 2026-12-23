# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Fragments.FormPolicies do
  @moduledoc """
  What the catalogue's forms with no table of their own share: who keeps the products may read and send one, and
  the action a form runs asks again, as that person.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, authorizers: [Ash.Policy.Authorizer]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions

  @names ["admin:dashboard:commerce:catalogue", "admin:api:commerce:catalogue"]

  multitenancy do
    strategy :context
    global? true
  end

  policies do
    policy always() do
      authorize_if {AccessPermissions, permissions: @names}
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :site_id, :uuid, public?: true
    attribute :collection_id, :uuid, public?: true, allow_nil?: false
    attribute :called, :string, writable?: false
    attribute :added, {:array, :term}, writable?: false
  end
end
