# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Samples.Policy do
  @moduledoc "A sample form: the Cards template, with switches that save as they are pressed."

  use Ash.Resource,
    domain: MishkaCommerce.Samples,
    data_layer: Ash.DataLayer.Ets,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Samples.Anyone]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  mishka_gervaz do
    form do
      fields do
        field :guests, :toggle do
          ui do
            label "Guests can buy"
            description "Nobody has to make an account."
            extra %{look: :row, saves: :at_once}
          end
        end

        field :mode, :segmented do
          options [{"Test", "test"}, {"Live", "live"}]
        end

        field :limit, :number do
          ui do
            suffix "days"
          end
        end
      end

      groups do
        group :checkout do
          fields [:guests]

          ui do
            label "Checkout"
          end
        end

        group :returns do
          fields [:mode, :limit]

          ui do
            label "Returns"
            columns 2
          end
        end
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read, :destroy, create: [:guests, :mode, :limit], update: [:guests, :mode, :limit]]
  end

  attributes do
    uuid_primary_key :id, writable?: true
    attribute :guests, :boolean, public?: true, allow_nil?: false, default: false
    attribute :mode, :string, public?: true, default: "test"
    attribute :limit, :integer, public?: true
  end
end
