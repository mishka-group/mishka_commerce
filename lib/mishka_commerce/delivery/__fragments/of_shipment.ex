# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.OfShipment do
  @moduledoc """
  What every row of a parcel has: its parcel, of the same store by the database's own key, and the store's own read. Nobody but the area writes one, in the
  transaction of what happened to the parcel.
  """

  use Spark.Dsl.Fragment,
    of: Ash.Resource,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :shipment, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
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
    policy action(:system_write) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id
  end

  relationships do
    belongs_to :shipment, MishkaCommerce.Delivery.Shipment do
      allow_nil? false
      attribute_public? true
    end
  end
end
