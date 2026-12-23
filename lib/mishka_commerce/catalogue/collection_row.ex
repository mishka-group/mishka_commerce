# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.CollectionRow do
  @moduledoc """
  A product as the page of a collection lists it: the rows of `MishkaCommerce.Catalogue.Product`, in the order of the
  collection. The page fixes two filters: `collection`, the id of which one, and `by`, who fills it:

    * `"hand"`: a person, in their order, so each row has its arrows and a cross;
    * `"sorted"`: a person, and the shop puts it in order, so only the cross;
    * `"rule"`: its rules, so neither.

  A press on an arrow or a cross reaches the page, which runs the action of the collection.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Resources.Fragments.CataloguePolicies]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.Calculations.OfProduct
  alias MishkaCommerce.Catalogue.{CollectionItem, Collections, Product}
  alias MishkaCommerceWeb.Parts.Catalogue.CollectionRows
  alias MishkaCommerceWeb.Templates.StepCards

  postgres do
    table "mishka_commerce_products"
    repo Application.compile_env!(:mishka_cms_core, :repo)
    migrate? false
  end

  mishka_gervaz do
    table do
      identity do
        name :commerce_collection_products
        route "/admin/dashboard/commerce/collections"
        stream_name :commerce_collection_products
      end

      source do
        actions do
          read {:master_read, :read}
          get :read
          destroy :read
        end

        preload do
          always [:listed]
        end
      end

      row do
        path &CollectionRows.path/1
      end

      columns do
        column :name do
          static true
          requires [:listed, :status, :sold_out_way]
          label fn -> dgettext("mishka_gervaz", "Product") end
        end
      end

      filters do
        filter :collection, :text do
          visible false

          apply fn query, id, %{current_user: user} -> Collections.rows(query, id, user) end
        end

        filter :by, :text do
          visible false
          apply fn query, _value, _state -> query end
        end
      end

      row_actions do
        action :move do
          type :event
          event "move"
          visible &CollectionRows.movable?/2
        end

        action :take_out do
          type :event
          event "take_out"
          visible &CollectionRows.by_hand?/2

          ui do
            label fn -> dgettext("mishka_gervaz", "Take out") end
            icon "x"
          end
        end
      end

      pagination do
        type :load_more
        page_size 12
        max_page_size 200

        ui do
          show_total false
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No product is in it"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No product is in it"),
                  icon: "tag"

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template StepCards

        keep_loaded_records true

        template_options entry: {CollectionRows, :entry},
                         testid: "commerce-collection-products",
                         more: &CollectionRows.more/0,
                         empty_text: &CollectionRows.empty_text/0
      end
    end
  end

  actions do
    read :read do
      description "The products of the store."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :status, :atom,
      public?: true,
      constraints: [one_of: [:draft, :live, :hidden, :archived]]

    attribute :sold_out_way, :atom, public?: true
    attribute :published_at, :utc_datetime_usec, public?: true
    attribute :inserted_at, :utc_datetime_usec, public?: true
  end

  relationships do
    has_one :product, Product, source_attribute: :id, destination_attribute: :id
    has_many :collection_items, CollectionItem, destination_attribute: :product_id
  end

  calculations do
    calculate :listed, :map, OfProduct
    calculate :price_from, MishkaCommerce.Amount, expr(product.price_from)
    calculate :price_from_worth, :decimal, expr(product.price_from_worth)

    calculate :sold_lately, :integer, expr(product.sold_lately(site_id: ^arg(:site_id))) do
      argument :site_id, :uuid, allow_nil?: false
    end

    calculate :name_in, :string, expr(product.name_in(language: ^arg(:language))) do
      argument :language, :string, allow_nil?: false
    end

    calculate :place_in, :integer do
      argument :collection_id, :uuid, allow_nil?: false

      calculation expr(
                    first(collection_items,
                      field: :position,
                      query: [filter: expr(collection_id == ^arg(:collection_id))],
                      authorize?: false
                    )
                  )
    end
  end
end
