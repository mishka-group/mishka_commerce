# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.PickRow do
  @moduledoc """
  The pick list: what is to be taken off the shelf for the orders to pick and to pack, one line for each variant with how many pieces and for how many orders. It has no
  table and is worked out from those orders (`MishkaCommerce.Delivery.ToSend`), at most the 500 oldest of them. A line is sorted by its name, so two sizes of one thing
  stand together.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Delivery.Preparations.PickList
  alias MishkaCommerce.Permissions
  alias MishkaCommerceWeb.Parts.Delivery.PickCells
  alias MishkaCommerceWeb.Templates.{Columns, Rows}
  alias MishkaGervaz.Table.Templates.Shared

  mishka_gervaz do
    table do
      identity do
        name :commerce_pick_list
        route "/admin/dashboard/commerce/fulfilment"
        stream_name :commerce_pick_list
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
          requires [:id, :name, :options, :sku, :look]
          label fn -> dgettext("mishka_gervaz", "Item") end
          render &PickCells.item/1

          ui do
            width "minmax(180px,2.4fr)"
            extra %{phone: :title}
          end
        end

        column :store do
          static true
          requires [:site_id]
          visible &__MODULE__.stores?/1
          label fn -> dgettext("mishka_gervaz", "Store") end

          ui do
            type Columns.Store
            width "minmax(100px,0.7fr)"
            extra %{phone: :line}
          end
        end

        column :pieces do
          static true
          requires [:pieces, :orders]
          label fn -> dgettext("mishka_gervaz", "Pieces") end
          render &PickCells.pieces/1

          ui do
            width "minmax(90px,0.7fr)"
            extra %{phone: :aside}
          end
        end
      end

      pagination do
        type :load_more
        page_size 200

        ui do
          show_total false
        end
      end

      empty_state message: dgettext_noop("mishka_gervaz", "Nothing to pick"), icon: "check"

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Rows

        template_options dense: true,
                         min_width: 0,
                         testid: "commerce-pick-list",
                         label: fn -> dgettext("mishka_gervaz", "Pick list") end,
                         empty_text: fn ->
                           dgettext(
                             "mishka_gervaz",
                             "What the next paid orders need stands here."
                           )
                         end
      end
    end
  end

  actions do
    read :read do
      description "What is to be taken off the shelf in the stores of the actor."
      primary? true
      pagination offset?: true, required?: false, countable: false, default_limit: 200
      prepare PickList
    end
  end

  policies do
    policy always() do
      authorize_if {AccessPermissions, permissions: Permissions.names(:delivery)}
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    attribute :id, :string, primary_key?: true, allow_nil?: false, public?: true
    attribute :site_id, :uuid, public?: true
    attribute :place, :integer, public?: true
    attribute :name, :string, public?: true
    attribute :options, :string, public?: true
    attribute :sku, :string, public?: true
    attribute :look, :map, public?: true
    attribute :pieces, :integer, public?: true
    attribute :orders, :integer, public?: true
  end

  relationships do
    belongs_to :site, MishkaCmsCore.Runtime.Site do
      domain MishkaCmsCore.Runtime
      define_attribute? false
    end
  end

  @doc false
  def stores?(state), do: Shared.across_tenants?(state)
end
