# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.LeakyResource do
  @moduledoc "A resource with each leak `MishkaCommerce.Test.VisitorLeaks` looks for."

  use Ash.Resource,
    domain: nil,
    validate_domain_inclusion?: false,
    data_layer: Ash.DataLayer.Ets,
    authorizers: [Ash.Policy.Authorizer]

  field_policies do
    field_policy [:cost, :kept] do
      authorize_if actor_present()
    end

    field_policy :* do
      authorize_if always()
    end
  end

  actions do
    defaults [:read]

    read :public_read do
      prepare build(select: [:id, :parent_id, :cost])
    end
  end

  policies do
    policy action(:public_read) do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :cost, :integer, public?: true
    attribute :kept, :integer, public?: true, filterable?: false, sortable?: false
    attribute :token, :string, public?: true, sensitive?: true
    attribute :note, :string, public?: true
  end

  relationships do
    belongs_to :parent, __MODULE__, public?: true, attribute_public?: true

    belongs_to :closed_parent, __MODULE__ do
      source_attribute :parent_id
      define_attribute? false
      public? true
      filterable? false
      sortable? false
    end

    has_many :children, __MODULE__, destination_attribute: :parent_id
  end

  aggregates do
    count :children_count, :children, public?: true
  end
end
