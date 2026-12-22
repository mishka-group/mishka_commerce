# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Pieces.Mail do
  @moduledoc "Sample emails under their headings: GroupedList with a switch a row."

  use Ash.Resource,
    domain: MishkaCommerceWeb.Pieces.Domain,
    fragments: [MishkaCommerceWeb.Pieces.Sample],
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  alias MishkaCommerceWeb.Pieces.Samples
  alias MishkaCommerceWeb.Templates.{Actions, Columns, GroupedList}

  mishka_gervaz do
    table do
      identity do
        name :sample_mails
        route "/admin/dashboard/commerce-pieces"
        stream_name :sample_mails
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
        column :name do
          label "Email"

          ui do
            type Columns.Lines
            width "minmax(0,1fr)"
            extra %{sub: :note, phone: :title}
          end
        end

        column :sent do
          label "Sent"

          ui do
            width "70px"
            align :right
            extra %{phone: :aside}
          end
        end
      end

      filters do
        filter :look, :text do
          visible false
          apply fn query, value, _state -> Ash.Query.set_argument(query, :look, value) end
        end
      end

      row_actions do
        actions_layout do
          width "46px"
        end

        action :switch do
          type Actions.Switch
          payload fn record -> %{id: record.id, on: record.on, label: record.name} end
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
        template GroupedList
        keep_loaded_records true

        template_options group: {__MODULE__, :group},
                         min_width: 460
      end
    end
  end

  actions do
    read :read do
      primary? true
      argument :look, :string
      pagination offset?: true, countable: false, required?: false, default_limit: 50
      prepare fn query, _context -> Samples.answer(query, __MODULE__, :mails) end
    end
  end

  attributes do
    attribute :note, :string, public?: true
    attribute :group, :string, public?: true
    attribute :sent, :integer, public?: true
    attribute :on, :boolean, public?: true
  end

  @doc false
  def group(%{group: "orders"}), do: %{key: "orders", label: "Orders"}

  def group(%{group: "carts"}),
    do: %{key: "carts", label: "Carts left behind", sub: "Only with a yes to news"}

  def group(%{group: "team"}), do: %{key: "team", label: "To your team"}
end
