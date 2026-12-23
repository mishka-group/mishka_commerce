# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.CollectionItem do
  @moduledoc """
  A product in a collection kept by hand, with its place in it. It is written from the collection's own actions alone
  (`MishkaCommerce.Catalogue.Changes.Contents`), under the collection's lock, so no two have one place. It goes with
  its product or its collection.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    fragments: [MishkaCommerce.Resources.Fragments.CataloguePolicies]

  alias MishkaCommerce.Catalogue.{Collection, Product}

  postgres do
    table "mishka_commerce_collection_items"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete

      reference :collection,
        on_delete: :delete,
        match_with: [site_id: :site_id],
        match_type: :full

      reference :product,
        on_delete: :delete,
        match_with: [site_id: :site_id],
        match_type: :full,
        index?: true
    end

    custom_indexes do
      index [:collection_id, :position]
    end
  end

  actions do
    read :read do
      description "What is in the collections kept by hand."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :system_add do
      description "Puts a product in, at a place."
      accept [:collection_id, :product_id, :position]
    end

    update :system_move do
      description "Gives it a place."
      accept [:position]
    end

    update :system_shift do
      description "Makes room for one that moves past it."
      accept []
      argument :by, :integer, allow_nil?: false
      change atomic_update(:position, expr(position + ^arg(:by)))
    end

    destroy :system_take_out do
      description "Takes the product out."
    end
  end

  policies do
    policy action([:system_add, :system_move, :system_shift, :system_take_out]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :position, :integer do
      allow_nil? false
      public? true
    end

    create_timestamp :inserted_at, public?: true
  end

  relationships do
    belongs_to :collection, Collection do
      allow_nil? false
      attribute_public? true
    end

    belongs_to :product, Product do
      allow_nil? false
      attribute_public? true
    end
  end

  identities do
    identity :once_in_each, [:collection_id, :product_id]
  end
end
