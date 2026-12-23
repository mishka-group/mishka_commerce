# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.FeedPart do
  @moduledoc """
  A piece of the file of a feed (`MishkaCommerce.Storefront.ProductFeed`), a thousand variants of it at most, packed. A file is the
  parts of one version in their order, so one of any size is written and sent without being held whole.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    fragments: [MishkaCommerce.Resources.Fragments.StorefrontPolicies]

  postgres do
    table "mishka_commerce_feed_parts"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :feed, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
    end
  end

  actions do
    read :read do
      description "The parts of the store's feeds."
      primary? true
      pagination keyset?: true, required?: false
    end

    read :public_part do
      description "One part of a file, for whoever has the address of the feed."
      get? true
      argument :feed_id, :uuid, allow_nil?: false
      argument :version, :uuid, allow_nil?: false
      argument :place, :integer, allow_nil?: false

      filter expr(
               feed_id == ^arg(:feed_id) and version == ^arg(:version) and place == ^arg(:place)
             )
    end

    create :system_write do
      description "Writes a part of a new version."
      accept [:feed_id, :version, :place, :body]
    end

    destroy :system_drop do
      description "Takes the parts of an old version away."
      primary? true
    end
  end

  policies do
    policy action(:public_part) do
      authorize_if always()
    end

    policy action([:system_write, :system_drop]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :version, :uuid, allow_nil?: false, public?: true
    attribute :place, :integer, allow_nil?: false, public?: true
    attribute :body, :binary, allow_nil?: false, public?: true
  end

  relationships do
    belongs_to :feed, MishkaCommerce.Storefront.ProductFeed do
      allow_nil? false
      attribute_public? true
    end
  end

  identities do
    identity :one_per_store, [:id]
    identity :one_a_place, [:feed_id, :version, :place]
  end
end
