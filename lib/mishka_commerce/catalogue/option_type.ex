# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.OptionType do
  @moduledoc """
  A choice a product offers, such as Size, with its values in their order. A product has at most three.
  A variant names its value of each by the option's name (`option_values` of
  `MishkaCommerce.Catalogue.Variant`), and a rename moves the variants with it.

  `looks` says what a value looks like, by the value: `%{"Moss" => %{"color" => "#8f9f7c"}}`, or `"media_id"`, a picture of
  the site's library. A value that is not in it has nothing of its own (`MishkaCommerce.Catalogue.Look`). `swatches` is the
  same with the picture's address, for whoever draws the choice.

  Written from the product only (`MishkaCommerce.Catalogue.Fragments.Part`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.CataloguePolicies,
      MishkaCommerce.Catalogue.Fragments.Part
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  @fields [:name, :values, :looks, :position]

  postgres do
    table "mishka_commerce_option_types"
  end

  guardedstruct do
    auto_wire true
    dynamic_field :looks, validator: {MishkaCommerce.Catalogue.Content.Swatches, :looks_field}
  end

  actions do
    create :create do
      description "Adds an option."
      primary? true
      accept [:product_id | @fields]
    end

    update :update do
      description "Changes an option, its values or its place."
      primary? true
      require_atomic? false
      accept @fields
    end

    read :public_read do
      description "What a visitor may read: the options of the live products."
      filter expr(product.status == :live)
      prepare build(sort: [:position])
    end
  end

  policies do
    policy action(:public_read) do
      authorize_if always()
    end
  end

  attributes do
    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 40
    end

    attribute :values, {:array, :string} do
      allow_nil? false
      public? true
      constraints min_length: 1, max_length: 24, items: [max_length: 40]
    end

    attribute :looks, :map do
      allow_nil? false
      default %{}
      public? true
      description "The colour or the picture of a value, by the value."
    end

    attribute :position, :integer do
      allow_nil? false
      default 0
      public? true
    end
  end

  calculations do
    calculate :swatches, :map, MishkaCommerce.Catalogue.Calculations.Swatches do
      public? true
      filterable? false
      sortable? false

      description "The colour, what is readable on it, and the picture of each value that has one."
    end
  end

  identities do
    identity :unique_name, [:product_id, :name] do
      message dgettext_noop("errors", "is there twice")
    end
  end
end
