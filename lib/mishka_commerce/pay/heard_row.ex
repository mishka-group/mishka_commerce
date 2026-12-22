# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.HeardRow do
  @moduledoc """
  The latest messages of one provider for a store, the newest first: those that were checked and kept
  (`MishkaCommerce.Pay.InboxEvent`), and those whose signature was wrong (`MishkaCommerce.Pay.WebhookRejection`). It has no
  table. The page fixes the filter `provider`.

  Both are read as the person who looks, and neither row holds what a listener or a provider said when one failed.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerceWeb.Parts.Pay.HeardRow, as: Cells
  alias MishkaCommerceWeb.Templates.MiniRows

  @most 6

  mishka_gervaz do
    table do
      identity do
        name :pay_heard
        route "/admin/dashboard/commerce/payments"
        stream_name :pay_heard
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

        column :type do
          label fn -> dgettext("mishka_gervaz", "Message") end
          render &Cells.type/1

          ui do
            width "minmax(0,1.6fr)"
            extra %{phone: :title}
          end
        end

        column :state do
          label fn -> dgettext("mishka_gervaz", "State") end
          render &Cells.state/1

          ui do
            width "140px"
            extra %{phone: :aside}
          end
        end

        column :at do
          label fn -> dgettext("mishka_gervaz", "When") end
          render &Cells.at/1

          ui do
            width "130px"
          end
        end
      end

      filters do
        filter :provider, :text do
          visible false
          apply fn query, value, _state -> Ash.Query.set_argument(query, :provider, value) end
        end
      end

      pagination do
        type :load_more
        page_size @most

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

      empty_state message: dgettext_noop("mishka_gervaz", "Nothing has come yet"),
                  icon: "bell"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MiniRows
      end
    end
  end

  actions do
    read :read do
      description "The latest messages of one provider for the actor's store."
      primary? true
      argument :provider, :string
      pagination offset?: true, required?: false, countable: false, default_limit: @most

      prepare fn query, %{actor: actor} ->
        provider = Ash.Query.get_argument(query, :provider)

        rows =
          case actor && FormStore.of(query.tenant, actor) do
            {:ok, site_id} when is_binary(site_id) and is_binary(provider) ->
              rows(site_id, provider, actor)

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
    attribute :type, :string, public?: true
    attribute :state, :atom, public?: true
    attribute :at, :utc_datetime_usec, public?: true
  end

  defp rows(site_id, provider, actor) do
    kept =
      for event <- MishkaCommerce.latest_pay_events!(site_id, provider, actor: actor),
          do: %{id: event.id, type: event.type, state: event.status, at: event.inserted_at}

    refused =
      for one <- MishkaCommerce.latest_pay_rejections!(site_id, provider, actor: actor),
          do: %{id: one.id, type: Cells.refused(one), state: :refused, at: one.last_at}

    (kept ++ refused)
    |> Enum.sort_by(& &1.at, {:desc, DateTime})
    |> Enum.take(@most)
    |> Enum.with_index(&struct!(__MODULE__, Map.put(&1, :place, &2)))
  end
end
