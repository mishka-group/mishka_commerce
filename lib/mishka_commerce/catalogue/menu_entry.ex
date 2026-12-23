# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.MenuEntry do
  @moduledoc """
  A collection in the menu of the site, in the order buyers see: the rows of `MishkaCommerce.Catalogue.Collection` that are in
  the menu and not hidden, for the card of the page Collections. A press on an arrow reaches the page, which runs
  `MishkaCommerce.move_collection_in_menu/3`.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Resources.Fragments.CataloguePolicies],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.Calculations.MenuShown
  alias MishkaCommerceWeb.Parts.Catalogue.{CollectionCards, CollectionRows}
  alias MishkaCommerceWeb.Templates.StepCards

  postgres do
    table "mishka_commerce_collections"
    repo Application.compile_env!(:mishka_cms_core, :repo)
    migrate? false
  end

  mishka_gervaz do
    table do
      identity do
        name :commerce_collection_menu
        route "/admin/dashboard/commerce/collections"
        stream_name :commerce_collection_menu
      end

      source do
        actions do
          read :read
          get :read
          destroy :read
        end

        preload do
          always [:shown]
        end
      end

      row do
        path &CollectionCards.path/1
      end

      columns do
        default_sort menu_position: :asc, id: :asc

        column :name do
          requires [:shown]
          label fn -> dgettext("mishka_gervaz", "Collection") end
        end
      end

      row_actions do
        action :move do
          type :event
          event "move"
        end
      end

      pagination do
        type :load_more
        page_size 20
        max_page_size 100
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No collection is in the menu"),
                  icon: "list"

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

        template_options entry: {CollectionRows, :menu_entry},
                         testid: "commerce-collection-menu",
                         empty_text: &CollectionRows.menu_empty/0
      end
    end
  end

  actions do
    read :read do
      description "The collections in the menu, those that are not hidden."
      primary? true
      filter expr(in_menu and not hidden and is_nil(removed_at))
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :name, :string, public?: true
    attribute :kind, :atom, public?: true, constraints: [one_of: [:hand, :rule]]
    attribute :match, :atom, public?: true, constraints: [one_of: [:all, :any]]
    attribute :rules, {:array, :map}, public?: true
    attribute :in_menu, :boolean, public?: true
    attribute :hidden, :boolean, public?: true
    attribute :menu_position, :integer, public?: true
    attribute :removed_at, :utc_datetime_usec
  end

  calculations do
    calculate :shown, :integer, MenuShown
  end
end
