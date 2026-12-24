# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.LookAt do
  @moduledoc """
  "Product to look at" of the preview on the page Custom fields: a mishka_gervaz form of one picker, never saved. Its page hands the
  records in the defaults, `%{choices: [{"Mug", id}], record_id: id}`, and hears a pick as `{:look_at, id}`.
  """

  use Ash.Resource, domain: MishkaCommerce, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  mishka_gervaz do
    form do
      identity do
        name :look_at
      end

      source do
        actions do
          create :choose
          read :read
        end

        access :update, false
      end

      fields do
        field :record_id, :select do
          options fn state -> (state.defaults || %{})[:choices] || [] end

          ui do
            label fn -> dgettext("mishka_gervaz", "Record to look at") end
          end
        end
      end

      hooks do
        on_validate &__MODULE__.picked/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read]

    create :choose do
      description "The record picked. Nothing is saved."
      accept [:record_id]
      manual fn changeset, _context -> Ash.Changeset.apply_attributes(changeset) end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :record_id, :uuid, public?: true
  end

  @doc "The form's `on_validate` hook: tells the page which record was picked. The params stay as they are."
  @spec picked(map(), map()) :: map()
  def picked(%{"form" => %{"record_id" => "" <> id}} = params, _state) when id != "" do
    send(self(), {:look_at, id})
    params
  end

  def picked(params, _state), do: params
end
