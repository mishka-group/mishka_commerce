# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Fragments.OwnTile do
  @moduledoc """
  For a record a seller gives a colour and an icon: a shipping zone, a box, the store. What nobody chose is a colour of the
  store's palette and the usual icon of its kind, as for a product (`MishkaCommerce.Catalogue.Look`).

      use Ash.Resource, fragments: [..., MishkaCommerce.Resources.Fragments.OwnTile], ...

      calculations do
        calculate :look, :struct, {OwnLook, usual: "globe", offered: ~w(globe plane truck)} do
          public? true
          constraints instance_of: MishkaCommerce.Catalogue.Look
        end
      end

  Its actions accept `:color` and `:icon`, its form has the fields `MishkaCommerceWeb.FieldTypes.Color` and `.IconPick`, and a
  page draws `Components.swatch look={zone.look}`. Then `mix ash.codegen`.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.Validations.KnownIcon

  validations do
    validate KnownIcon, on: [:create, :update], where: [present(:icon), changing(:icon)]

    validate match(:color, ~r/\A#[0-9a-f]{6}\z/),
      where: [present(:color), changing(:color)],
      message: dgettext_noop("errors", "is a colour such as #8f9f7c")
  end

  attributes do
    attribute :icon, :string do
      public? true
      constraints max_length: 80
      description "The icon of its tile. Nothing is the usual one of its kind."
    end

    attribute :color, :string do
      public? true
      constraints max_length: 7
      description "The colour of its tile, `#8f9f7c`. Nothing is one of the store's palette."
    end
  end
end
