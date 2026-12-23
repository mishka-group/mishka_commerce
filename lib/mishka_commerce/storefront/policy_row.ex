# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.PolicyRow do
  @moduledoc """
  The pages of rules of a store on the page Storefront: a list with no table, read from
  `MishkaCommerce.Storefront.Policies.all/1`. The page fixes the filter `language`.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Storefront.Policies
  alias MishkaCommerceWeb.Parts.Storefront.PageRow
  alias MishkaCommerceWeb.Templates.{Columns, MiniRows}

  mishka_gervaz do
    table do
      identity do
        name :policy_pages
        route "/admin/dashboard/commerce/storefront"
        stream_name :policy_pages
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

        column :name do
          label fn -> dgettext("mishka_gervaz", "Page") end
          static true
          requires [:name, :plugin]
          render &PageRow.policy/1

          ui do
            width "minmax(100px,1fr)"
            extra %{phone: :title}
          end
        end

        column :path do
          label fn -> dgettext("mishka_gervaz", "Address") end
          render &PageRow.address/1

          ui do
            width "minmax(130px,1.5fr)"
          end
        end

        column :links do
          label fn -> dgettext("mishka_gervaz", "Linked in") end

          ui do
            type Columns.Chips
            width "minmax(100px,1fr)"
            extra %{of: {PageRow, :links}, most: 3}
          end
        end

        column :state do
          label fn -> dgettext("mishka_gervaz", "State") end
          render &PageRow.state/1

          ui do
            width "92px"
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
          width "176px"
        end

        action :start do
          type :event
          event "policy_start"
          visible fn row, _state -> row.state == :missing end

          ui do
            label fn -> dgettext("mishka_gervaz", "Start from a text") end
          end
        end

        action :publish do
          type :event
          event "policy_publish"
          visible fn row, _state -> row.state == :draft end

          ui do
            label fn -> dgettext("mishka_gervaz", "Publish") end
          end
        end

        action :edit do
          type :event
          event "policy_edit"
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

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MiniRows
        template_options testid: "commerce-policy-pages", row_label: :name, min_width: 680
      end
    end
  end

  actions do
    read :read do
      description "The pages of rules of the actor's store."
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
    attribute :name, :string, public?: true
    attribute :plugin, :string, public?: true
    attribute :path, :string, public?: true
    attribute :links, {:array, :string}, public?: true, default: []
    attribute :state, :atom, public?: true, constraints: [one_of: [:missing, :draft, :live]]
    attribute :edit, :string, public?: true
  end

  @doc "The pages of rules of the store, as `actor` sees them."
  @spec of(String.t(), String.t(), map()) :: [struct()]
  def of(site_id, language, actor) do
    for {kind, place} <- site_id |> Policies.all() |> Enum.with_index() do
      page_id = kind.page && kind.page.id

      struct!(__MODULE__, %{
        id: kind.slug,
        place: place,
        page_id: page_id,
        name: PageRow.words(kind.label),
        plugin: kind.brought_by,
        path: Policies.address(site_id, kind, language),
        links: kind.links,
        state: kind.state,
        edit: PageRow.editor(page_id, actor)
      })
    end
  end

  defp rows(query, opts) do
    case Ash.Query.get_argument(query, :language) do
      language when is_binary(language) -> of(opts[:tenant], language, opts[:actor])
      _none -> []
    end
  end
end
