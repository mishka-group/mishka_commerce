# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Fragments.CollectionList do
  @moduledoc """
  The gallery of the page Collections (#32): a card for each, in the order they were made, six at a time. The counts of its tabs
  are the page's own numbers (`MishkaCommerce.Catalogue.Collections.counts/1`), and what each holds is counted once its card is
  there (`MishkaCommerceWeb.Parts.Catalogue.CollectionCount`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.Collections
  alias MishkaCommerceWeb.Parts.Catalogue.CollectionCards
  alias MishkaCommerceWeb.Shared.Search
  alias MishkaCommerceWeb.Templates.{Cards, Gallery}

  mishka_gervaz do
    table do
      identity do
        name :commerce_collections
        route "/admin/dashboard/commerce/collections"
        stream_name :commerce_collections
      end

      source do
        actions do
          read {:master_list, :list}
          get :read
          destroy :read
        end

        preload do
          always [:listed, :drafts_count, :archived_count]
          master [:site]
        end
      end

      realtime do
        enabled true
        prefix "commerce:collection"
      end

      row do
        path &CollectionCards.path/1
      end

      columns do
        default_sort inserted_at: :asc

        column :name do
          requires [:listed]
          label fn -> dgettext("mishka_gervaz", "Collection") end
        end
      end

      filters do
        filter :state, :tabs do
          options &CollectionCards.tabs/0
          include_all dgettext_noop("mishka_gervaz", "All")
          apply &CollectionCards.of_tab/3

          counts fn _query, %{current_user: user} ->
            %{all: all, hand: hand, rule: rule, hidden: hidden} = Collections.counts(user)
            %{"" => all, "hand" => hand, "rule" => rule, "hidden" => hidden}
          end

          ui do
            label fn -> dgettext("mishka_gervaz", "How it is filled") end
          end
        end

        filter :q, :text do
          apply &Search.by/3

          ui do
            label fn -> dgettext("mishka_gervaz", "Search") end
            placeholder fn -> dgettext("mishka_gervaz", "Search a collection…") end
          end
        end
      end

      pagination do
        type :load_more
        page_size 6
        max_page_size 60

        ui do
          show_total true
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No collection yet"),
                  filtered_message: dgettext_noop("mishka_gervaz", "No collection matches"),
                  icon: "layers"

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        mode :bidirectional
        prefix "collections"
        params [:filters, :search]
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Gallery

        template_options card: Cards.CollectionCard,
                         entry: {CollectionCards, :card},
                         card_width: 340,
                         surface: true,
                         testid: "commerce-collections",
                         found: &CollectionCards.found/1,
                         label: fn -> dgettext("mishka_gervaz", "Collections") end,
                         more: &CollectionCards.more/0,
                         empty_text: &CollectionCards.empty_text/0
      end
    end
  end
end
