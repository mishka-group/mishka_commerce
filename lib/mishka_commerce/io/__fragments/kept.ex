# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Fragments.Kept do
  @moduledoc """
  What a row that belongs to a run (`MishkaCommerce.Io.Run`) has beside its own: the run, its store, and who may read it, the person
  who asked for the run and nobody else.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, authorizers: [Ash.Policy.Authorizer]

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Resources.Checks.{AdminAction, Master}

  multitenancy do
    strategy :attribute
    attribute :site_id
    global? false
  end

  actions do
    read :read do
      description "The rows of the runs the person asked for."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :master_read do
      description "The same in every store, for a master."
      multitenancy :bypass_all
      pagination offset?: true, keyset?: true, required?: false, countable: true
      validate {TenantContext, require_master: true}
    end

    destroy :system_drop do
      description "Takes it away with what it was for."
      primary? true
    end
  end

  policies do
    policy AdminAction do
      authorize_if Master
      authorize_if expr(site_id == ^actor(:site_id))
    end

    policy AdminAction do
      forbid_unless {MishkaCommerce.Io.Checks.OwnRun, []}
      authorize_if always()
    end

    policy action([:system_write, :system_drop]) do
      forbid_if always()
    end
  end

  relationships do
    belongs_to :site, MishkaCmsCore.Runtime.Site do
      domain MishkaCmsCore.Runtime
      allow_nil? false
      attribute_public? true
    end

    belongs_to :run, MishkaCommerce.Io.Run do
      allow_nil? false
      attribute_public? true
    end
  end
end
