# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.LowFromForm do
  @moduledoc """
  The number one variant is low from: a form with no table of its own over
  `MishkaCommerce.Stock.Shelf.set_low_from`. The page hands the variant in the form's `defaults`,
  `%{variant_id: id, low_from: 6}`.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Stock.Fragments.FormPolicies],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Stock.Actions.FromForm
  alias MishkaCommerceWeb.FieldTypes.Whole

  mishka_gervaz do
    form do
      identity do
        name :commerce_stock_low
      end

      source do
        actions do
          create :save
          read :read
        end

        access :update, false
      end

      fields do
        field :low_from, Whole do
          required true
          min 0
          max 999

          ui do
            label fn -> dgettext("mishka_gervaz", "Counts as low from, units") end

            description fn ->
              dgettext("mishka_gervaz", "0 turns the warning off for this variant.")
            end
          end
        end
      end

      hooks do
        before_save &FromForm.handed/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read]

    create :save do
      description "Sets the number of the variant the page named."
      primary? true
      accept [:variant_id, :low_from]
      manual {FromForm, does: :low_from}
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :variant_id, :uuid, public?: true, allow_nil?: false
    attribute :low_from, :integer, public?: true, allow_nil?: false
    attribute :called, :string, writable?: false
  end
end
