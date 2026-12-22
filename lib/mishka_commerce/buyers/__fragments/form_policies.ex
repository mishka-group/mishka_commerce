# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Fragments.FormPolicies do
  @moduledoc """
  What the buyers' forms with no table of their own share: they are the site's of the person who fills them,
  and nobody without the customers permission reads or sends one. What a form does is asked again by the action
  it runs, as that person.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, authorizers: [Ash.Policy.Authorizer]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions

  @names ["admin:dashboard:commerce:customer", "admin:api:commerce:customer"]

  policies do
    policy always() do
      authorize_if {AccessPermissions, permissions: @names}
    end
  end

  multitenancy do
    strategy :context
    global? true
  end
end
