# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.ShopPage do
  @moduledoc """
  The pages of the shop as the page Storefront lists them, in one language: a list with no table, read from the pages of the site
  (`MishkaCommerce.Storefront.Pages.all/1`). The page fixes the filter `language`.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Storefront.Pages
  alias MishkaCommerceWeb.Parts.Storefront.PageRow
  alias MishkaCommerceWeb.Templates.{Actions, Columns, MiniRows}

  mishka_gervaz do
    table do
      identity do
        name :shop_pages
        route "/admin/dashboard/commerce/storefront"
        stream_name :shop_pages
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

        column :title do
          label fn -> dgettext("mishka_gervaz", "Page") end

          ui do
            width "minmax(92px,1fr)"
            extra %{phone: :title}
          end
        end

        column :path do
          label fn -> dgettext("mishka_gervaz", "Address") end
          render &PageRow.address/1

          ui do
            width "minmax(110px,1.2fr)"
          end
        end

        column :blocks do
          label fn -> dgettext("mishka_gervaz", "Blocks on it") end

          ui do
            type Columns.Chips
            width "minmax(120px,1.4fr)"
            extra %{of: {PageRow, :blocks}, most: 3}
          end
        end

        column :state do
          label fn -> dgettext("mishka_gervaz", "State") end
          render &PageRow.state/1

          ui do
            width "104px"
            extra %{phone: :aside}
          end
        end
      end

      filters do
        filter :language, :text do
          visible false
          apply fn query, value, _state -> Ash.Query.set_argument(query, :language, value) end
        end
      end

      row_actions do
        actions_layout do
          width "104px"
        end

        action :show do
          type Actions.Switch
          event "page_show"
          visible fn row, _state -> row.state != :missing end
          payload &PageRow.switch/1
        end

        action :again do
          type :event
          event "page_again"
          visible fn row, _state -> row.state == :missing end

          ui do
            label fn -> dgettext("mishka_gervaz", "Add this page") end
            icon "plus"
          end
        end

        action :edit do
          type :event
          event "page_edit"
          visible fn row, _state -> is_binary(row.edit) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Change it in the page builder") end
            icon "edit"
          end
        end
      end

      pagination do
        type :load_more
        page_size 20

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

      empty_state message: dgettext_noop("mishka_gervaz", "The shop has no page yet"), icon: "doc"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MiniRows
        template_options testid: "commerce-shop-pages", row_label: :title, min_width: 620
      end
    end
  end

  actions do
    read :read do
      description "The pages of the shop of the actor's store."
      primary? true
      argument :language, :string
      pagination offset?: true, required?: false, countable: false, default_limit: 20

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
    attribute :page_id, :string, public?: true
    attribute :title, :string, public?: true
    attribute :description, :string, public?: true
    attribute :path, :string, public?: true
    attribute :language, :string, public?: true
    attribute :blocks, {:array, :string}, public?: true, default: []
    attribute :state, :atom, public?: true, constraints: [one_of: [:shown, :stopped, :missing]]
    attribute :edit, :string, public?: true
  end

  @doc "The pages of the store in `language`, as `actor` sees them."
  @spec of(String.t(), String.t(), map()) :: [struct()]
  def of(site_id, language, actor) do
    for {row, place} <- site_id |> Pages.rows(language) |> Enum.with_index() do
      struct!(
        __MODULE__,
        Map.merge(row, %{
          place: place,
          language: language,
          edit: PageRow.editor(row.page_id, actor)
        })
      )
    end
  end

  defp rows(query, opts) do
    case Ash.Query.get_argument(query, :language) do
      language when is_binary(language) -> of(opts[:tenant], language, opts[:actor])
      _none -> []
    end
  end
end
