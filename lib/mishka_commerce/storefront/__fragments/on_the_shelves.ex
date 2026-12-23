# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Fragments.OnTheShelves do
  @moduledoc """
  The one read a list of the shop is made with, for `MishkaCommerce.Catalogue.Product`: a page of the shop, a search, a block
  on any page. What a visitor may ask is an argument of it and nothing else, so no address filters or sorts on a field.
  `MishkaCommerce.Storefront.Listing` turns an address into these.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, authorizers: [Ash.Policy.Authorizer]

  alias MishkaCommerce.Catalogue.Calculations.NameIn
  alias MishkaCommerce.Stock.Preparations.OnTheSite
  alias MishkaCommerce.Storefront.Preparations.Asked

  actions do
    read :public_shelf do
      description "The live products with their words in a language, as a visitor asked for them."
      filter expr(status == :live)
      pagination offset?: true, required?: false, countable: true, max_page_size: 100

      argument :language, :string, allow_nil?: false, constraints: [max_length: 35]

      argument :terms, :string do
        constraints max_length: 2_000
        description "What is searched, as `MishkaCommerce.Storefront.Terms.query/2` writes it."
      end

      argument :codes, {:array, :string} do
        default []
        constraints max_length: 60, items: [max_length: 120]
        description "The words of the search as they are, for a SKU and a tag."
      end

      argument :among, {:array, :uuid} do
        constraints max_length: 1_000
        description "Only these, in this order: what a plugin's search found."
      end

      argument :least, MishkaCommerce.Amount,
        constraints: [min: 0, max: MishkaCommerce.Amount.most()]

      argument :most, MishkaCommerce.Amount,
        constraints: [min: 0, max: MishkaCommerce.Amount.most()]

      argument :in_stock, :boolean, default: false

      argument :options, :map do
        default %{}
        description "The values asked of each option, by its name."
      end

      argument :on_sale, :boolean, default: false

      argument :slug, :string, description: "Only what is in the collection at this address."

      argument :order, :atom do
        default :newest
        constraints one_of: [:best_match, :featured, :newest, :price_up, :price_down, :name]
        description "`:featured` is the order of the collection itself."
      end

      prepare OnTheSite
      prepare Asked
    end
  end

  calculations do
    calculate :named_so, :boolean do
      description "Whether its name, and not only its text, has the words of a search."
      argument :languages, {:array, :string}, allow_nil?: false
      argument :terms, :string, allow_nil?: false, constraints: [max_length: 2_000]

      calculation expr(
                    exists(
                      texts,
                      state == :live and language in ^arg(:languages) and
                        not exists(
                          product.texts,
                          state == :live and
                            fragment(
                              "array_position(?::text[], ?::text) < array_position(?::text[], ?::text)",
                              ^arg(:languages),
                              language,
                              ^arg(:languages),
                              parent(language)
                            )
                        ) and
                        fragment(
                          "setweight(to_tsvector('simple', coalesce(?, '')), 'A') @@ to_tsquery('simple', ?)",
                          name,
                          ^arg(:terms)
                        )
                    )
                  )
    end

    calculate :shown_as, :string, {NameIn, live?: true} do
      description "The name a visitor who reads `language` sees, for the order of a list. The order is the database's."
      argument :language, :string, allow_nil?: false
    end

    calculate :place_among, :integer do
      description "Its place in a list of ids."
      argument :ids, {:array, :uuid}, allow_nil?: false
      calculation expr(fragment("array_position(?::uuid[], ?)", ^arg(:ids), id))
    end
  end

  policies do
    policy action(:public_shelf) do
      authorize_if always()
    end
  end
end
