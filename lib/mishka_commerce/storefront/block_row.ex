# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.BlockRow do
  @moduledoc """
  The blocks a store has for the page builder, as cards: a list with no table, read from `MishkaCommerce.Storefront.Blocks.all/1`.
  A block that is only a part of others, such as a price, is not listed.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Storefront.Blocks
  alias MishkaCommerceWeb.Parts.Storefront.BlockCard
  alias MishkaCommerceWeb.Templates.Gallery

  mishka_gervaz do
    table do
      identity do
        name :shop_blocks
        route "/admin/dashboard/commerce/storefront"
        stream_name :shop_blocks
      end

      source do
        read_in_process true

        actions do
          read :read
          get :read
          destroy :read
        end
      end

      columns do
        default_sort place: :asc

        column :label do
          label fn -> dgettext("mishka_gervaz", "Block") end
        end
      end

      filters do
        filter :q, :text do
          apply fn query, value, _state -> Ash.Query.set_argument(query, :q, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Search") end
            placeholder fn -> dgettext("mishka_gervaz", "Search a block…") end
          end
        end
      end

      row_actions do
        action :open do
          type :event
          event "block_open"

          ui do
            label fn -> dgettext("mishka_gervaz", "See its settings") end
            icon "eye"
          end
        end
      end

      pagination do
        type :load_more
        page_size 60

        ui do
          show_total false
        end
      end

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No block fits"), icon: "search"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Gallery

        template_options card: BlockCard,
                         testid: "commerce-shop-blocks",
                         card_width: 200,
                         gap: 12,
                         plain: true,
                         row_label: :label
      end
    end
  end

  actions do
    read :read do
      description "The blocks of the actor's store."
      primary? true
      argument :q, :string
      pagination offset?: true, required?: false, countable: false, default_limit: 60

      prepare fn query, %{actor: actor} -> FormStore.fill(query, actor, &rows/2) end
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    attribute :id, :string, primary_key?: true, allow_nil?: false, public?: true
    attribute :place, :integer, public?: true
    attribute :label, :string, public?: true
    attribute :what, :string, public?: true
    attribute :icon, :string, public?: true
    attribute :shape, :atom, public?: true, constraints: [one_of: [:grid, :detail, :list]]
    attribute :plugin, :string, public?: true
    attribute :there, :boolean, public?: true
    attribute :pages, {:array, :string}, public?: true, default: []
    attribute :settings, :term, public?: true
  end

  @doc "The blocks of the store that stand on their own, in the reader's words."
  @spec of(String.t()) :: [struct()]
  def of(site_id) do
    for {block, place} <- site_id |> Blocks.all() |> Enum.with_index(),
        %{} = said <- [BlockCard.said(block)] do
      struct!(
        __MODULE__,
        Map.merge(said, %{
          id: block.component,
          place: place,
          there: block.there?,
          pages: Enum.map(block.pages, & &1.title),
          settings: block.settings
        })
      )
    end
  end

  defp rows(query, opts) do
    looked =
      query |> Ash.Query.get_argument(:q) |> to_string() |> String.trim() |> String.downcase()

    opts[:tenant]
    |> of()
    |> Enum.filter(&String.contains?(String.downcase("#{&1.label} #{&1.what}"), looked))
  end
end
