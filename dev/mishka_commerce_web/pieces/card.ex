# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Pieces.Card do
  @moduledoc "One sample of every card of Gallery but the product's."

  use Ash.Resource,
    domain: MishkaCommerceWeb.Pieces.Domain,
    fragments: [MishkaCommerceWeb.Pieces.Sample],
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  alias MishkaCommerceWeb.Pieces.Samples
  alias MishkaCommerceWeb.Templates.{Actions, Gallery}

  mishka_gervaz do
    table do
      identity do
        name :sample_cards
        route "/admin/dashboard/commerce-pieces"
        stream_name :sample_cards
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
        template Gallery

        template_options card: MishkaCommerceWeb.Pieces.AnyCard, card_width: 340
      end
    end
  end

  actions do
    read :read do
      primary? true
      argument :look, :string
      pagination offset?: true, countable: false, required?: false, default_limit: 50
      prepare fn query, _context -> Samples.answer(query, __MODULE__, :cards) end
    end
  end

  attributes do
    attribute :place, :integer, public?: true
    attribute :card, :atom, public?: true
    attribute :on, :boolean, public?: true
  end
end
