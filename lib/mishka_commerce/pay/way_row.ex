# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.WayRow do
  @moduledoc """
  The ways to pay of a store in the order a buyer sees them, each with how much it is used and how often it goes
  through. It has no table: a row is a way of the store (`MishkaCommerce.Pay.Way`) with the words of its plugin and its part of
  the last 30 days (`MishkaCommerce.Pay.Report`).

  The page of one provider fixes the filter `provider`, and there a way is not moved: the order is one for the whole
  checkout.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Pay.{Report, WayInfo}
  alias MishkaCommerceWeb.Parts.Pay.WayEntry
  alias MishkaCommerceWeb.Templates.{Actions, StepCards}
  alias MishkaPay.Provider

  mishka_gervaz do
    table do
      identity do
        name :pay_ways
        route "/admin/dashboard/commerce/payments"
        stream_name :pay_ways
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
          label fn -> dgettext("mishka_gervaz", "Way to pay") end
        end
      end

      row_actions do
        action :move do
          type :event
          event "move"
          visible fn way, _state -> way.movable end
        end

        action :text do
          type Actions.Opens
          event "way_text"
          visible fn way, _state -> way.by_hand and not way.movable end
          payload fn way -> %{id: way.id, window: "commerce-provider-text"} end

          ui do
            label fn -> dgettext("mishka_gervaz", "Change the text") end
            icon "edit"
          end
        end

        action :switch do
          type Actions.Switch
          event "way_switch"
          payload &WayEntry.switch/1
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
        page_size 100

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

      empty_state message: dgettext_noop("mishka_gervaz", "No way to pay yet"),
                  icon: "card"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template StepCards
        keep_loaded_records true

        template_options entry: {WayEntry, :entry},
                         row_label: :name,
                         empty_text: &WayEntry.empty/0
      end
    end
  end

  actions do
    read :read do
      description "The ways to pay of the actor's store, or those of one provider."
      primary? true
      argument :provider, :string
      pagination offset?: true, required?: false, countable: false, default_limit: 100

      prepare fn query, %{actor: actor} ->
        provider = Ash.Query.get_argument(query, :provider)

        rows =
          case actor && FormStore.of(query.tenant, actor) do
            {:ok, site_id} when is_binary(site_id) ->
              rows(provider, tenant: site_id, actor: actor)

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
    attribute :summary, :string, public?: true
    attribute :icon, :string, public?: true
    attribute :provider, :string, public?: true
    attribute :provider_name, :string, public?: true
    attribute :open, :boolean, public?: true
    attribute :offered, :boolean, public?: true
    attribute :movable, :boolean, public?: true
    attribute :by_hand, :boolean, public?: true
    attribute :buyer_text, :string, public?: true
    attribute :sums, :term, public?: true
    attribute :share, :float, public?: true
  end

  defp rows(provider, scope) do
    connections = scope |> MishkaCommerce.pay_connections!() |> Map.new(&{&1.provider, &1})
    report = MishkaCommerce.payment_report!(scope)
    all = Report.sums(report)

    for row <- MishkaCommerce.pay_ways!(scope),
        provider in [nil, row.provider],
        connection = connections[row.provider],
        info = WayInfo.of(row, connection) do
      sums = Report.sums(report, &of_way?(&1, row))

      struct!(__MODULE__,
        id: row.id,
        place: row.position,
        name: info.label,
        summary: info.summary,
        icon: info.icon,
        provider: row.provider,
        provider_name: Provider.label_of(row.provider),
        open: connection != nil and connection.state == :on,
        offered: row.offered,
        movable: provider == nil,
        by_hand: info.by_hand,
        buyer_text: info.buyer_text,
        sums: sums,
        share: Report.part(sums.through + sums.failed, all.through + all.failed)
      )
    end
  end

  defp of_way?(%{provider: provider}, %{provider: provider, method: nil}), do: true
  defp of_way?(%{provider: provider, way: way}, %{provider: provider, method: way}), do: true
  defp of_way?(_group, _row), do: false
end
