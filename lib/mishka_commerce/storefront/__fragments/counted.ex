# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Fragments.Counted do
  @moduledoc """
  What a count of the storefront is, whatever it counts: a day and a number, read by who keeps the storefront and written by the
  system alone (`MishkaCommerce.Storefront.Tally`).
  """

  use Spark.Dsl.Fragment,
    of: Ash.Resource,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias AshOban.Checks.AshObanInteraction

  postgres do
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end
  end

  actions do
    read :read do
      description "The store's counts."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :system_every do
      description "The counts of every store, for the job that forgets the old ones."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    destroy :system_forget do
      description "Forgets a day."
      primary? true
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action([:system_every, :system_forget, :system_count]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :day, :date, allow_nil?: false, public?: true
    attribute :count, :integer, allow_nil?: false, default: 0, public?: true
  end

  identities do
    identity :one_per_store, [:id]
  end
end
