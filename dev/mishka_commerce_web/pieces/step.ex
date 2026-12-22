# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Pieces.Step do
  @moduledoc "Sample steps of an order: StepCards side by side."

  use Ash.Resource,
    domain: MishkaCommerceWeb.Pieces.Domain,
    fragments: [MishkaCommerceWeb.Pieces.Sample],
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  alias MishkaCommerceWeb.Pieces.Samples
  alias MishkaCommerceWeb.Templates.StepCards

  mishka_gervaz do
    table do
      identity do
        name :sample_steps
        route "/admin/dashboard/commerce-pieces"
        stream_name :sample_steps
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
          label "Name"
        end
      end

      filters do
        filter :look, :text do
          visible false
          apply fn query, value, _state -> Ash.Query.set_argument(query, :look, value) end
        end
      end

      row_actions do
        action :move do
          type :event
          event "move"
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

      presentation do
        ui_adapter MishkaCmsCoreWeb.UIAdapters.Admin
        template StepCards
        keep_loaded_records true
        template_options look: :flow, entry: {MishkaCommerceWeb.Pieces.Step, :entry}
      end
    end
  end

  actions do
    read :read do
      primary? true
      argument :look, :string
      pagination offset?: true, countable: false, required?: false, default_limit: 50
      prepare fn query, _context -> Samples.answer(query, __MODULE__, :steps) end
    end
  end

  attributes do
    attribute :place, :integer, public?: true
    attribute :icon, :string, public?: true
    attribute :who, :string, public?: true
    attribute :target, :string, public?: true
    attribute :waiting, :string, public?: true
  end

  @doc false
  def entry(record, _state),
    do: %{
      name: record.name,
      icon: record.icon,
      who: record.who,
      note: record.who,
      target: record.target,
      waiting: record.waiting,
      waiting_path: "/admin/dashboard/commerce-pieces",
      source: "Core"
    }
end
