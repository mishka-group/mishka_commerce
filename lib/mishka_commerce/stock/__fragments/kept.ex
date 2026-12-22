# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Fragments.Kept do
  @moduledoc """
  What every table of the stock has: the repo, its id and times, the store's read, and who else may look:
  whoever holds `admin:dashboard:commerce:catalogue` in the store reads the stock without changing it.

  A resource with rows a person of the catalogue has no business with (the buyers who wait) says so by
  leaving this fragment out.
  """

  use Spark.Dsl.Fragment,
    of: Ash.Resource,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Resources.Checks.Master

  @looks [
    :read,
    :master_read,
    :master_get,
    :list,
    :master_list,
    :log,
    :master_log,
    :places,
    :master_places,
    :on_the_way,
    :master_on_the_way
  ]
  @lookers ["admin:dashboard:commerce:catalogue", "admin:api:commerce:catalogue"]

  postgres do
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end
  end

  actions do
    read :read do
      description "The store's rows."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end
  end

  policies do
    bypass action(@looks) do
      forbid_unless {AccessPermissions, permissions: @lookers}
      authorize_if Master
      authorize_if expr(site_id == ^actor(:site_id))
    end
  end

  attributes do
    uuid_v7_primary_key :id
    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end
end
