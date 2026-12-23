# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.FlowRow do
  @moduledoc """
  The steps of a store as the cards of the page Order flow, each with the orders that wait at it. It has no table: a row is a
  step that is on (`MishkaCommerce.Orders.FlowStep`) with its part of `MishkaCommerce.Orders.FlowReport`.

  The page says which card is open by the `"step"` of the table's path, so a press draws the cards again and reads no filter.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerceWeb.Parts.Orders.FlowEntry
  alias MishkaCommerceWeb.Templates.StepCards

  mishka_gervaz do
    table do
      identity do
        name :commerce_flow
        route "/admin/dashboard/commerce/flow"
        stream_name :commerce_flow
      end

      source do
        read_in_process true

        actions do
          read :read
          get :read
          destroy :read
        end
      end

      row do
        event "step_open"
        payload fn step -> %{key: step.key} end
      end

      columns do
        default_sort place: :asc

        column :name do
          label fn -> dgettext("mishka_gervaz", "Step") end
        end
      end

      row_actions do
        action :move do
          type :event
          event "move"
          visible fn step, _state -> step.kind == :store end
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

      empty_state message: dgettext_noop("mishka_gervaz", "No step yet"), icon: "flow"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template StepCards
        keep_loaded_records true

        template_options look: :flow, entry: {FlowEntry, :entry}, row_label: :name
      end
    end
  end

  actions do
    read :read do
      description "The steps orders of the actor's store go through, first to last."
      primary? true
      pagination offset?: true, required?: false, countable: false, default_limit: 100

      prepare fn query, %{actor: actor} ->
        rows =
          case actor && FormStore.of(query.tenant, actor) do
            {:ok, site_id} when is_binary(site_id) -> rows(tenant: site_id, actor: actor)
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
    attribute :key, :string, public?: true
    attribute :place, :integer, public?: true
    attribute :name, :string, public?: true
    attribute :icon, :string, public?: true
    attribute :kind, :atom, public?: true
    attribute :who, :string, public?: true
    attribute :target_hours, :integer, public?: true
    attribute :waiting, :integer, public?: true
    attribute :last, :boolean, public?: true
  end

  defp rows(scope) do
    steps = MishkaCommerce.flow_steps!(scope)
    %{waiting: waiting, arrived: arrived} = MishkaCommerce.flow_report!(scope)

    for {step, place} <- Enum.with_index(steps) do
      last? = place == length(steps) - 1

      struct!(__MODULE__,
        id: step.id,
        key: step.key,
        place: place,
        name: step.label,
        icon: step.icon,
        kind: step.kind,
        who: step.who,
        target_hours: step.target_hours,
        waiting: if(last?, do: arrived, else: waiting[step.key] || 0),
        last: last?
      )
    end
  end
end
