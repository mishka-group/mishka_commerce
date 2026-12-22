# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Samples.Gated do
  @moduledoc "A sample form with one of each gate gervaz and Ash have, each over a value of its own name."

  use Ash.Resource,
    domain: MishkaCommerce.Samples,
    data_layer: Ash.DataLayer.Ets,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [MishkaGervaz.Resource]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  @texts ~w(open masters_group masters_field hidden_group hidden_field create_only by_role readonly
            child orphan forbidden loose loose_masters)a

  field_policies do
    field_policy :forbidden do
      authorize_if actor_attribute_equals(:role, :master)
    end

    field_policy :* do
      authorize_if always()
    end
  end

  mishka_gervaz do
    form do
      fields do
        field :open, :text
        field :masters_group, :text

        field :masters_field, :text do
          restricted true
        end

        field :hidden_group, :text

        field :hidden_field, :text do
          visible fn _state -> false end
        end

        field :create_only, :text do
          show_on :create
        end

        field :by_role, :text do
          restricted fn state -> state.current_user.role == :staff end
        end

        field :readonly, :text do
          readonly fn state -> state.current_user.role == :staff end
        end

        field :nothing, :text

        field :child, :text do
          depends_on :open
        end

        field :orphan, :text do
          depends_on :nothing
        end

        field :forbidden, :text
        field :loose, :text

        field :loose_masters, :text do
          restricted true
        end
      end

      groups do
        group :everyone do
          fields [
            :open,
            :masters_field,
            :hidden_field,
            :create_only,
            :by_role,
            :readonly,
            :nothing,
            :child,
            :orphan,
            :forbidden
          ]
        end

        group :masters do
          restricted true
          fields [:masters_group]
        end

        group :nobody do
          visible fn _state -> false end
          fields [:hidden_group]
        end
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
      end
    end
  end

  actions do
    defaults [:read, :destroy, create: [:nothing | @texts], update: [:nothing | @texts]]
  end

  policies do
    policy always() do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id, writable?: true
    attribute :nothing, :string, public?: true
    for name <- @texts, do: attribute(name, :string, public?: true)
  end

  @doc "The fields that hold a value, each its own name between two marks."
  def texts, do: @texts
end
