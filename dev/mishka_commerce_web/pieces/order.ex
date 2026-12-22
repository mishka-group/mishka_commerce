# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Pieces.Order do
  @moduledoc "Sample orders: Lanes with one next step a row, and MiniRows."

  use Ash.Resource,
    domain: MishkaCommerceWeb.Pieces.Domain,
    fragments: [MishkaCommerceWeb.Pieces.Sample],
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  alias MishkaCommerceWeb.Pieces.Samples
  alias MishkaCommerceWeb.Templates.{Actions, Columns, Lanes, MiniRows}

  mishka_gervaz do
    table do
      identity do
        name :sample_orders
        route "/admin/dashboard/commerce-pieces"
        stream_name :sample_orders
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
        default_sort name: :desc

        column :name do
          label "Order"

          ui do
            type Columns.Lines
            width "120px"
            extra %{sub: :age, mono: true, phone: :title}
          end
        end

        column :buyer do
          label "Customer"

          ui do
            type Columns.Lines
            width "minmax(130px,1fr)"
            extra %{sub: :city}
          end
        end

        column :items do
          label "Items"

          ui do
            width "minmax(140px,1.2fr)"
            extra %{phone: :line}
          end
        end

        column :payment do
          label "Payment"

          ui do
            type Columns.StatePill
            width "120px"
            extra %{kind: :payment, phone: :pill}
          end
        end

        column :total do
          label "Total"

          ui do
            type Columns.Money
            width "90px"
            align :right
            extra %{phone: :aside}
          end
        end
      end

      filters do
        filter :lane, :tabs do
          options [{"To pack", "pack"}, {"To send", "send"}, {"To pick up", "pickup"}]
          include_all "Everything"
          counts &__MODULE__.counts/1
          apply fn query, value, _state -> Ash.Query.set_argument(query, :lane, value) end
        end

        filter :look, :text do
          visible false
          apply fn query, value, _state -> Ash.Query.set_argument(query, :look, value) end
        end
      end

      row_actions do
        action :next_step do
          type Actions.NextStep
          payload &__MODULE__.next_step/1
        end
      end

      pagination do
        type :load_more
        page_size 5

        ui do
          show_total false
        end
      end

      empty_state message: "Nothing waits here", icon: "check"

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCmsCoreWeb.UIAdapters.Admin
        template Lanes
        switchable_templates [Lanes, MiniRows]

        template_options lanes: :lane,
                         lane_info: {__MODULE__, :lane},
                         lanes_title: "What to do now",
                         lanes_sub: "The oldest order first",
                         switcher: false
      end
    end
  end

  actions do
    read :read do
      primary? true
      argument :look, :string
      argument :lane, :string
      pagination offset?: true, countable: false, required?: false, default_limit: 5

      prepare fn query, _context ->
        Samples.answer(query, __MODULE__, :orders, fn row, query ->
          Ash.Query.get_argument(query, :lane) in [nil, "", row.lane]
        end)
      end
    end
  end

  attributes do
    attribute :age, :string, public?: true
    attribute :buyer, :string, public?: true
    attribute :city, :string, public?: true
    attribute :items, :string, public?: true
    attribute :total, :term, public?: true
    attribute :payment, :atom, public?: true
    attribute :delivery, :atom, public?: true
    attribute :lane, :string, public?: true
    attribute :store, :string, public?: true
  end

  @doc false
  def counts(_query) do
    rows = Samples.rows(:orders)
    rows |> Enum.frequencies_by(& &1.lane) |> Map.put("", length(rows))
  end

  @doc false
  def lane("pack"),
    do: %{icon: "box", tone: :warn, note: "Oldest 9 hours", auto: "Prints the packing slip"}

  def lane("send"), do: %{icon: "truck", tone: :info, note: "Courier at 16:00"}
  def lane("pickup"), do: %{icon: "store", tone: :ok, note: "2 come today"}
  def lane(_all), do: %{icon: "layers", note: "Every step"}

  @doc false
  def next_step(%{lane: "pack", id: id}), do: %{id: id, step: "pack", label: "Pack it"}
  def next_step(%{lane: "send", id: id}), do: %{id: id, step: "send", label: "Mark as sent"}
  def next_step(_record), do: nil
end
