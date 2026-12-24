# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.FieldsForm do
  @moduledoc """
  What one order or one customer has in the custom fields of its store: a form with no table of its own, which saves into the
  record by its own action, so who may change it is asked there. The page hands it `record`, `record_id`, `site_id` and the
  `custom` the record has, as the form's `defaults`.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Custom.Changes.SaveIntoRecord
  alias MishkaCommerceWeb.FieldTypes.CustomFields

  mishka_gervaz do
    form do
      identity do
        name :commerce_record_fields
      end

      source do
        actions do
          create :save
          read :read
        end

        access :update, false
      end

      fields do
        field :custom, CustomFields do
          options &CustomFields.of_page/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Custom fields") end
          end
        end
      end

      hooks do
        before_save &__MODULE__.about/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  @doc "The form's `before_save` hook: the record the page is about, whatever was sent."
  @spec about(map(), map()) :: map()
  def about(%{"form" => values} = params, %{defaults: %{record: record, record_id: id}}) do
    named = %{"record" => to_string(record), "record_id" => id}
    %{params | "form" => Map.merge(values, named)}
  end

  actions do
    defaults [:read]

    create :save do
      description "Saves them into the record, by the record's own action."
      primary? true
      accept [:record, :record_id, :custom]
      manual SaveIntoRecord
    end
  end

  policies do
    policy always() do
      authorize_if actor_present()
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :record, :atom,
      allow_nil?: false,
      public?: true,
      constraints: [one_of: [:order, :customer]]

    attribute :record_id, :uuid, allow_nil?: false, public?: true
    attribute :custom, :map, default: %{}, public?: true
  end
end
