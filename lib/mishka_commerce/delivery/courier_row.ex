# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.CourierRow do
  @moduledoc """
  Couriers a store can ask for a price, one for each plugin that is on (`MishkaCommerce.Plugin.Carrier`), with whether it
  can answer now. They are asked together, for half a second at most, so one that hangs holds no page up. It has no table: what is installed says what is here.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Failure, PluginRun, Plugins}
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Plugin.Carrier
  alias MishkaCommerceWeb.Parts.Delivery.CourierEntry
  alias MishkaCommerceWeb.Templates.Cards.CarrierCard
  alias MishkaGervaz.Messages

  @limit 500

  mishka_gervaz do
    table do
      identity do
        name :commerce_couriers
        route "/admin/dashboard/commerce/shipping"
        stream_name :commerce_couriers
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
          label fn -> dgettext("mishka_gervaz", "Courier") end
        end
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

      empty_state message: dgettext_noop("mishka_gervaz", "No courier is connected"),
                  icon: "truck"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.Templates.Gallery

        template_options testid: "commerce-shipping-couriers",
                         card: CarrierCard,
                         entry: {CourierEntry, :entry},
                         columns: 1,
                         gap: 8,
                         plain: true,
                         empty_text: &CourierEntry.empty/0
      end
    end
  end

  actions do
    read :read do
      description "The couriers that are on in the actor's store."
      primary? true
      pagination offset?: true, required?: false, countable: false, default_limit: 50

      prepare fn query, %{actor: actor} ->
        case actor && FormStore.of(query.tenant, actor) do
          {:ok, site_id} when is_binary(site_id) ->
            Ash.DataLayer.Simple.set_data(query, rows(site_id))

          _no_store ->
            Ash.DataLayer.Simple.set_data(query, [])
        end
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
    attribute :state, :atom, public?: true, constraints: [one_of: [:on, :off, :failed]]
    attribute :why, :string, public?: true
  end

  defp rows(site_id) do
    plugins = Plugins.all(Carrier, site_id)

    plugins
    |> Enum.map(fn plugin ->
      ask = Messages.in_caller_locale(fn -> Failure.guarded(plugin, :state, [site_id]) end)
      Task.Supervisor.async_nolink(PluginRun.supervisor(), ask)
    end)
    |> Task.yield_many(timeout: @limit, on_timeout: :kill_task)
    |> Enum.zip(plugins)
    |> Enum.with_index(fn {{_task, said}, plugin}, place -> row(plugin, state(said), place) end)
  end

  defp row(plugin, state, place) do
    %{key: key, label: label, summary: summary} = plugin.info()
    struct!(__MODULE__, Map.merge(state, %{id: key, place: place, name: label, summary: summary}))
  end

  defp state({:ok, {:ok, :on}}), do: %{state: :on}
  defp state({:ok, {:ok, {:off, why}}}) when is_binary(why), do: %{state: :off, why: why}
  defp state(_failed_or_no_answer), do: %{state: :failed}
end
