# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.MoveForm do
  @moduledoc """
  Units of one variant from one place of a store to another: a form with no table of its own over
  `MishkaCommerce.Stock.Shelf.move_stock`. The page may hand the place they leave in the form's `defaults`
  (`%{site_id: _, from_id: _}`).
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Stock.Fragments.FormPolicies],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.StoreField
  alias MishkaCommerce.Stock.Actions.FromForm
  alias MishkaCommerceWeb.FieldTypes.Whole
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Stock.Change

  mishka_gervaz do
    form do
      identity do
        name :commerce_stock_move
      end

      source do
        actions do
          create :move
          read :read
        end

        access :update, false
      end

      groups do
        group :move do
          fields [:site_id, :from_id, :to_id, :variant_id, :units]

          ui do
            columns 2
          end
        end
      end

      fields do
        field :site_id, :relation do
          resource MishkaCmsCore.Runtime.Site
          restricted true
          show_on :create
          required true
          display_field :name
          search_field :name
          mode :search
          readonly &StoreField.handed?/1
          load &StoreField.stores/2

          ui do
            span 2
            label &StoreField.label/0
          end
        end

        field :from_id, :select do
          required true
          options &Change.places/1

          ui do
            label fn -> dgettext("mishka_gervaz", "From") end
            placeholder fn -> dgettext("mishka_gervaz", "Choose a place") end
          end
        end

        field :to_id, :select do
          required true
          options &Change.places/1

          ui do
            label fn -> dgettext("mishka_gervaz", "To") end
            placeholder fn -> dgettext("mishka_gervaz", "Choose a place") end
          end
        end

        field :variant_id, :relation do
          required true
          resource MishkaCommerce.Stock.Shelf
          mode :search
          page_size 20
          load_action {:master_list, :list}
          load &Change.variants_there/2
          search_field :known_as
          display_field &Change.variant_label/1

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Variant") end
            placeholder fn -> dgettext("mishka_gervaz", "Part of a name, an option or a SKU") end
            empty_text fn -> dgettext("mishka_gervaz", "No variant fits") end
          end
        end

        field :units, Whole do
          required true
          min 1
          max 99_999

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Units") end
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit TypedPick.Submit
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read]

    create :move do
      description "Moves the units, as the person who sent the form."
      primary? true
      accept [:site_id, :from_id, :to_id, :variant_id, :units]
      manual {FromForm, does: :move}
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :site_id, :uuid, public?: true
    attribute :from_id, :uuid, public?: true, allow_nil?: false
    attribute :to_id, :uuid, public?: true, allow_nil?: false
    attribute :variant_id, :uuid, public?: true, allow_nil?: false
    attribute :units, :integer, public?: true, allow_nil?: false, constraints: [min: 1]
    attribute :called, :string, writable?: false
    attribute :group_id, :uuid, writable?: false
  end
end
