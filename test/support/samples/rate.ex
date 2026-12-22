# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Samples.Rate do
  @moduledoc "A sample form: the Split template, with Money and Countries."

  use Ash.Resource,
    domain: MishkaCommerce.Samples,
    data_layer: Ash.DataLayer.Ets,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Samples.Anyone]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  mishka_gervaz do
    form do
      fields do
        field :name, :text do
          required true
        end

        field :price_minor, MishkaCommerceWeb.FieldTypes.Money do
          required true
          options fn state -> MishkaCommerceWeb.FieldTypes.Money.options(state, max: 100_000) end

          ui do
            label "Price"
          end
        end

        field :countries, MishkaCommerceWeb.FieldTypes.Countries do
          options home: "DE", notes: %{"FR" => "In Europe"}, rest: true

          ui do
            span 2
          end
        end
      end

      groups do
        group :rate do
          fields [:name, :price_minor, :countries]

          ui do
            label "Rate"
            columns 2
          end
        end
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Split
      end
    end
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:name, :price_minor, :countries],
      update: [:name, :price_minor, :countries]
    ]
  end

  attributes do
    uuid_primary_key :id, writable?: true
    attribute :name, :string, public?: true, allow_nil?: false
    attribute :price_minor, :integer, public?: true, allow_nil?: false
    attribute :countries, {:array, :string}, public?: true, default: []
  end
end
