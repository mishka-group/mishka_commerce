# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Samples.Order do
  @moduledoc "A sample form: the Read template, with a field of each sort."

  use Ash.Resource,
    domain: MishkaCommerce.Samples,
    data_layer: Ash.DataLayer.Ets,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Samples.Anyone]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  mishka_gervaz do
    form do
      fields do
        field :number, :text
        field :paid, :toggle

        field :state, :select do
          options [{"On its way", "sent"}]
        end

        field :total_minor, MishkaCommerceWeb.FieldTypes.Money do
          options currency: "USD"

          ui do
            label "Total"
          end
        end

        field :note, :textarea
        field :token, :password
        field :placed_on, :date
      end

      groups do
        group :order do
          fields [:number, :paid, :state, :total_minor]

          ui do
            label "Order"
          end
        end

        group :more do
          fields [:note, :token, :placed_on]

          ui do
            label "More"
          end
        end
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Read
      end
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:number, :paid, :state, :total_minor, :note, :token, :placed_on],
      update: [:number, :paid, :state, :total_minor, :note, :token, :placed_on]
    ]
  end

  attributes do
    uuid_primary_key :id, writable?: true
    attribute :number, :string, public?: true
    attribute :paid, :boolean, public?: true
    attribute :state, :string, public?: true
    attribute :total_minor, :integer, public?: true
    attribute :note, :string, public?: true
    attribute :token, :string, public?: true, sensitive?: true
    attribute :placed_on, :date, public?: true
  end
end
