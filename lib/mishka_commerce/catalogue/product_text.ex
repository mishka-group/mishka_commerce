# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.ProductText do
  @moduledoc """
  A product's words in one language: one row a language, so a language that has none is not translated
  yet. The first language of the site is the main one: its row is always there, with a name, and it is
  seen when the product is live. Another language is seen once its own `state` is live too.

  The address (`slug`) is the language's own, one a store and language. When a product that was live gets
  another, the one before stays in `former_slugs`, so its page can send a visitor on
  (`MishkaCommerce.former_product_text/2`).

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

  alias MishkaCommerce.Catalogue.Preparations.FirstText

  @fields [
    :language,
    :name,
    :tagline,
    :description,
    :slug,
    :former_slugs,
    :seo_title,
    :seo_description,
    :state
  ]

  postgres do
    table "mishka_commerce_product_texts"

    custom_indexes do
      index [:former_slugs], using: "gin", all_tenants?: true
    end

    custom_statements do
      statement :search do
        up """
        CREATE INDEX mishka_commerce_product_texts_search_index ON mishka_commerce_product_texts USING gin (
          (setweight(to_tsvector('simple', coalesce(name, '')), 'A') || setweight(to_tsvector('simple', coalesce(tagline, '') || ' ' || coalesce(description, '')), 'B'))
        )
        """

        down "DROP INDEX mishka_commerce_product_texts_search_index"
      end
    end
  end

  guardedstruct do
    auto_wire true
    field :name, :string, derives: "sanitize(trim, squish)"
    field :tagline, :string, derives: "sanitize(trim, squish)"
    field :description, :string, derives: "sanitize(trim)"
    field :seo_title, :string, derives: "sanitize(trim, squish)"
    field :seo_description, :string, derives: "sanitize(trim, squish)"
  end

  actions do
    create :create do
      description "Adds the words of a language."
      primary? true
      accept [:product_id | @fields]
    end

    update :update do
      description "Changes the words of a language."
      primary? true
      require_atomic? false
      accept @fields -- [:language]
    end

    read :public_read do
      description "What a visitor may read: the live languages of the live products."
      pagination keyset?: true, required?: false
      filter expr(state == :live and product.status == :live)
    end

    read :public_by_slug do
      description "The live words a product is read by in a language, at the address they have. One row or none."
      get? true
      argument :language, :string, allow_nil?: false
      argument :slug, :string, allow_nil?: false
      prepare FirstText
      filter expr(slug == ^arg(:slug) and state == :live and product.status == :live)
    end

    read :public_by_former_slug do
      description "The live words of a product that has or had this address in another language or before: where a visitor is sent on to."
      get? true
      argument :language, :string, allow_nil?: false
      argument :slug, :string, allow_nil?: false
      prepare FirstText

      filter expr(
               state == :live and product.status == :live and
                 exists(
                   product.texts,
                   state == :live and
                     (slug == ^arg(:slug) or
                        fragment("? @> ARRAY[?]::text[]", former_slugs, ^arg(:slug)))
                 )
             )
    end
  end

  policies do
    policy action([:public_read, :public_by_slug, :public_by_former_slug]) do
      authorize_if always()
    end
  end

  validations do
    for field <- [:name, :slug] do
      validate present(field) do
        where attribute_equals(:state, :live)
        message dgettext_noop("errors", "is needed before this language goes live")
      end
    end
  end

  attributes do
    attribute :language, :string do
      allow_nil? false
      public? true
      constraints max_length: 35
      description "One of the site's languages, as a BCP 47 code."
    end

    attribute :name, :string do
      public? true
      constraints max_length: 120
    end

    attribute :tagline, :string do
      public? true
      constraints max_length: 160
      description "One line under the name."
    end

    attribute :description, :string do
      public? true
      constraints max_length: 20_000, trim?: false
    end

    attribute :slug, :string do
      public? true
      constraints max_length: 200
      description "Its address in this language, one a store and language."
    end

    attribute :former_slugs, {:array, :string} do
      allow_nil? false
      default []
      public? true
      description "The addresses it had while it was live, the last one first."
    end

    attribute :seo_title, :string do
      public? true
      constraints max_length: 120
      description "The title a search engine shows. The name, when left out."
    end

    attribute :seo_description, :string do
      public? true
      constraints max_length: 160
    end

    attribute :state, :atom do
      allow_nil? false
      default :draft
      public? true
      constraints one_of: [:live, :draft]
    end
  end

  identities do
    identity :one_per_language, [:product_id, :language]

    identity :unique_address, [:language, :slug] do
      field_names [:slug]
      message dgettext_noop("errors", "another product has this address")
    end
  end
end
