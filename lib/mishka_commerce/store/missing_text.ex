# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.MissingText do
  @moduledoc """
  What of a store is not written yet in one language, the first to write at the top: a list with no table, read from the
  plugins of `MishkaCommerce.Plugin.Texts`. The page fixes the filter `language`.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Store.Helpers.ShopTexts
  alias MishkaCommerceWeb.Parts.Store.MissingRow
  alias MishkaCommerceWeb.Templates.MiniRows

  @most 200

  mishka_gervaz do
    table do
      identity do
        name :missing_texts
        route "/admin/dashboard/commerce/languages"
        stream_name :missing_texts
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
          static true
          requires [:name, :path]
          label fn -> dgettext("mishka_gervaz", "What") end
          render &MissingRow.name/1

          ui do
            width "minmax(0,1.4fr)"
            extra %{phone: :title}
          end
        end

        column :what do
          label fn -> dgettext("mishka_gervaz", "Missing") end

          ui do
            width "minmax(0,1fr)"
          end
        end

        column :state do
          label fn -> dgettext("mishka_gervaz", "State") end
          render &MissingRow.state/1

          ui do
            width "120px"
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

      pagination do
        type :load_more
        page_size 8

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

      empty_state message:
                    dgettext_noop("mishka_gervaz", "Everything is written in this language"),
                  icon: "check"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MiniRows
      end
    end
  end

  actions do
    read :read do
      description "What is missing in one language of the actor's store."
      primary? true
      argument :language, :string
      pagination offset?: true, required?: false, countable: false, default_limit: 8

      prepare fn query, %{actor: actor} ->
        language = Ash.Query.get_argument(query, :language)

        rows =
          case actor && FormStore.of(query.tenant, actor) do
            {:ok, site_id} when is_binary(site_id) and is_binary(language) ->
              rows(site_id, language)

            _no_store ->
              []
          end

        Ash.DataLayer.Simple.set_data(query, rows)
      end
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    attribute :id, :string, primary_key?: true, allow_nil?: false, public?: true
    attribute :place, :integer, public?: true
    attribute :name, :string, public?: true
    attribute :what, :string, public?: true
    attribute :state, :atom, public?: true, constraints: [one_of: [:not_started, :partly]]
    attribute :path, :string, public?: true
  end

  defp rows(site_id, language) do
    for {gap, place} <- site_id |> ShopTexts.missing(language, @most) |> Enum.with_index(),
        do: struct(__MODULE__, Map.put(gap, :place, place))
  end
end
