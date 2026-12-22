# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.ProviderRow do
  @moduledoc """
  The payment providers of a store as cards: every one that is installed, where the store stands with it, and what came
  through it in the last 30 days. It has no table: a row is a provider of mishka_pay with the store's connection
  (`MishkaCommerce.Pay.Connection`) and its share of the report (`MishkaCommerce.Pay.Report`).

  A provider that was taken out of the install stays in the list while the store has a connection with it, since what
  was paid there can still be given back.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Pay.{Keys, Report, Setup}
  alias MishkaCommerceWeb.Parts.Pay.ProviderEntry
  alias MishkaCommerceWeb.Templates.Cards.ProviderCard
  alias MishkaCommerceWeb.Templates.Gallery
  alias MishkaPay.Provider

  mishka_gervaz do
    table do
      identity do
        name :pay_providers
        route "/admin/dashboard/commerce/payments"
        stream_name :pay_providers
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
          label fn -> dgettext("mishka_gervaz", "Provider") end
        end
      end

      row_actions do
        action :connect do
          type :event
          event "provider_connect"
          visible fn provider, _state -> provider.state in [:not_connected, :broken] end

          ui do
            label fn -> dgettext("mishka_gervaz", "Connect") end
            icon "plug"
          end
        end
      end

      row do
        path fn provider -> "/admin/dashboard/commerce/payments/#{provider.id}" end
      end

      pagination do
        type :load_more
        page_size 50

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

      empty_state message: dgettext_noop("mishka_gervaz", "No payment provider is installed"),
                  icon: "plug"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Gallery

        template_options card: ProviderCard,
                         entry: {ProviderEntry, :entry},
                         card_width: 290,
                         gap: 12,
                         row_label: :name
      end
    end
  end

  actions do
    read :read do
      description "The providers of the actor's store."
      primary? true
      pagination offset?: true, required?: false, countable: false, default_limit: 50

      prepare fn query, %{actor: actor} ->
        rows =
          case actor && FormStore.of(query.tenant, actor) do
            {:ok, site_id} when is_binary(site_id) -> rows(query, tenant: site_id, actor: actor)
            _no_store -> []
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
    attribute :state, :atom, public?: true
    attribute :by_hand, :boolean, public?: true
    attribute :site_id, :string, public?: true
    attribute :connected_at, :utc_datetime_usec, public?: true
    attribute :unfinished, :boolean, public?: true
    attribute :sums, :term, public?: true
    attribute :share, :float, public?: true
  end

  defp rows(query, scope) do
    connections = scope |> MishkaCommerce.pay_connections!() |> Map.new(&{&1.provider, &1})
    report = Report.for_rows(query, scope)
    all = Report.sums(report)
    offered = Enum.map(Provider.offered(), & &1.id())

    (offered ++ Map.keys(connections))
    |> Enum.uniq()
    |> Enum.map(&row(&1, connections[&1], report, all, scope[:tenant]))
    |> Enum.sort_by(&{&1.state == :not_connected, &1.by_hand, &1.name})
    |> Enum.with_index(&%{&1 | place: &2})
  end

  defp row(id, connection, report, all, site_id) do
    sums = Report.sums(report, &(&1.provider == id))

    struct!(__MODULE__,
      id: id,
      site_id: site_id,
      name: Provider.label_of(id),
      state: Setup.state(connection),
      by_hand: Keys.by_hand?(id),
      connected_at: connection && connection.connected_at,
      unfinished: Setup.missing(connection) != [],
      sums: sums,
      share: Report.share(sums.paid, all.paid)
    )
  end
end
