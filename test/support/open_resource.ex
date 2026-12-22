# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.OpenResource do
  @moduledoc "A resource with each hole `mix mishka_commerce.authorizers` looks for."

  use Ash.Resource,
    domain: nil,
    validate_domain_inclusion?: false,
    data_layer: Ash.DataLayer.Ets,
    authorizers: [Ash.Policy.Authorizer]

  actions do
    defaults [:read, :destroy, create: []]

    read :public_list

    action :count_all, :integer do
      run fn _input, _context -> {:ok, 0} end
    end

    action :count_own, :integer do
      run fn _input, _context -> {:ok, 0} end
    end
  end

  policies do
    bypass actor_present() do
      authorize_if always()
    end

    policy action([:read, :destroy]) do
      authorize_if always()
    end

    policy action(:count_all) do
      authorize_if always()
    end

    policy action(:count_own) do
      authorize_if MishkaCommerce.Resources.Checks.OwnStore
    end

    policy action(:create) do
      authorize_if expr(site_id == ^actor(:site_id))
    end
  end

  multitenancy do
    strategy :attribute
    attribute :site_id
  end

  attributes do
    uuid_primary_key :id
    attribute :site_id, :uuid
  end
end
