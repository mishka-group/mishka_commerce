# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Fragments.Part do
  @moduledoc """
  What every part of a product has: its product, of the same store by the database's own key, and
  the rule that `:create`, `:update` and `:destroy` run from the product alone
  (`MishkaCommerce.Catalogue.Checks.FromProduct`). It goes when the product goes.
  """

  use Spark.Dsl.Fragment,
    of: Ash.Resource,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias MishkaCommerce.Catalogue.Checks.FromProduct

  postgres do
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :product, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
    end
  end

  actions do
    read :read do
      description "The store's rows."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    destroy :destroy do
      description "Takes the part off its product, from the product's own save."
      primary? true
      require_atomic? false
    end
  end

  policies do
    policy action([:create, :update, :destroy]) do
      authorize_if FromProduct
    end
  end

  attributes do
    uuid_v7_primary_key :id
    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    belongs_to :product, MishkaCommerce.Catalogue.Product do
      allow_nil? false
      attribute_public? true
    end
  end
end
