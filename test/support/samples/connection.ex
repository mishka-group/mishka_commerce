# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Samples.Connection do
  @moduledoc "A sample form with secrets: a password field, and a plugin's settings that hold two."

  use Ash.Resource,
    domain: MishkaCommerce.Samples,
    data_layer: Ash.DataLayer.Ets,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Samples.Anyone]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Resources.Changes.SealSecrets
  alias MishkaCommerce.Samples.Settings

  mishka_gervaz do
    form do
      fields do
        field :name, :text do
          required true
        end

        field :token, :password

        field :settings, MishkaCommerceWeb.FieldTypes.StructFields do
          options &MishkaCommerce.Samples.settings/1
        end
      end

      groups do
        group :connection do
          fields [:name, :token, :settings]
        end
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:name, :token, :settings]
      change {SealSecrets, attribute: :token}
      change {SealSecrets, attribute: :settings, struct: Settings}
    end

    update :update do
      primary? true
      accept [:name, :token, :settings]
      require_atomic? false
      change {SealSecrets, attribute: :token}
      change {SealSecrets, attribute: :settings, struct: Settings}
    end

    update :forget_token do
      change set_attribute(:token, nil)
    end
  end

  attributes do
    uuid_primary_key :id, writable?: true
    attribute :name, :string, public?: true, allow_nil?: false
    attribute :token, :string, public?: true, sensitive?: true
    attribute :settings, :map, public?: true, default: %{}, sensitive?: true
    update_timestamp :updated_at
  end
end
