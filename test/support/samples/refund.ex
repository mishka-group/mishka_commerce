# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Samples.Refund do
  @moduledoc "A sample form: the Confirm template."

  use Ash.Resource,
    domain: MishkaCommerce.Samples,
    data_layer: Ash.DataLayer.Ets,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Samples.Anyone]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  mishka_gervaz do
    form do
      fields do
        field :reason, :textarea do
          required true
        end
      end

      groups do
        group :refund do
          fields [:reason]
        end
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Confirm
      end
    end
  end

  actions do
    defaults [:read, :destroy, create: [:reason], update: [:reason]]
  end

  attributes do
    uuid_primary_key :id, writable?: true
    attribute :reason, :string, public?: true, allow_nil?: false
  end
end
