# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Test.Gated do
  @moduledoc """
  A table with one of each gate, for the test that holds every Commerce template against gervaz's stock
  one: a column, a filter, a filter group, a row action, a bulk action and a field that is open to
  everyone, to a master alone, and to who may work on orders.
  """

  use Ash.Resource,
    domain: MishkaCommerceWeb.Test.GatedDomain,
    data_layer: Ash.DataLayer.Ets,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [MishkaGervaz.Resource]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions

  field_policies do
    field_policy :cost do
      authorize_if expr(is_nil(^actor(:site_id)))
    end

    field_policy :* do
      authorize_if always()
    end
  end

  mishka_gervaz do
    table do
      identity do
        name :gated
        route "/gated"
        stream_name :gated
      end

      source do
        read_in_process true

        actions do
          read :read
          get :read
          destroy :destroy
        end
      end

      columns do
        column :name do
          label "ColOpen"

          ui do
            extra %{edit: %{type: :text}}
          end
        end

        column :hint do
          label "ColHidden"
          visible false
        end

        column :margin do
          label "ColMaster"
          visible fn state -> state.master_user? end
        end

        column :price do
          label "ColOrders"
          visible &__MODULE__.orders?/1

          ui do
            extra %{edit: %{type: :text}}
          end
        end

        column :cost do
          label "ColCost"

          ui do
            extra %{edit: %{type: :text}}
          end
        end
      end

      filters do
        filter :name, :text do
          ui do
            label "FilterOpen"
            placeholder "FilterOpen"
          end
        end

        filter :hint, :text do
          restricted true

          ui do
            label "FilterMaster"
            placeholder "FilterMaster"
          end
        end

        filter :price, :text do
          visible &__MODULE__.orders?/1

          ui do
            label "FilterOrders"
            placeholder "FilterOrders"
          end
        end

        filter :margin, :text do
          ui do
            label "FilterGrouped"
            placeholder "FilterGrouped"
          end
        end
      end

      filter_groups do
        group :closed do
          filters [:margin]
          restricted true
        end
      end

      bulk_actions do
        action :bulk_open do
          event :bulk_open

          ui do
            label "BulkOpen"
          end
        end

        action :bulk_master do
          event :bulk_master
          restricted true

          ui do
            label "BulkMaster"
          end
        end

        action :bulk_archived do
          event :bulk_archived
          visible :archived

          ui do
            label "BulkArchived"
          end
        end
      end

      row_actions do
        action :act_open do
          type :event
          event "act_open"

          ui do
            label "ActOpen"
          end
        end

        action :act_master do
          type :event
          event "act_master"
          restricted true

          ui do
            label "ActMaster"
          end
        end

        action :act_orders do
          type :event
          event "act_orders"
          visible fn _record, state -> __MODULE__.orders?(state) end

          ui do
            label "ActOrders"
          end
        end

        action :act_never do
          type :event
          event "act_never"
          visible false

          ui do
            label "ActNever"
          end
        end

        action :remove do
          type :destroy
          restricted true

          ui do
            label "ActRemove"
          end
        end

        action :edit_cells do
          type :event
          event "edit_cells"
          visible fn _record, state -> __MODULE__.orders?(state) end
        end

        action :move do
          type :event
          event "move"
          visible fn _record, state -> __MODULE__.orders?(state) end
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
        template MishkaCommerceWeb.Templates.Rows
        keep_loaded_records true

        template_options entry: {__MODULE__, :entry},
                         save: {__MODULE__, :save},
                         card: MishkaCommerceWeb.Templates.Cards.ProviderCard,
                         group: {__MODULE__, :group},
                         look: :feed,
                         lanes: :name
      end
    end
  end

  actions do
    defaults [:destroy, create: :*, update: :*]

    read :read do
      primary? true
      pagination offset?: true, countable: true, required?: false, default_limit: 20
    end
  end

  policies do
    policy always() do
      authorize_if always()
    end
  end

  multitenancy do
    strategy :attribute
    attribute :site_id
    global? true
  end

  attributes do
    uuid_primary_key :id
    attribute :site_id, :uuid, public?: true
    attribute :name, :string, public?: true
    attribute :hint, :string, public?: true
    attribute :margin, :string, public?: true
    attribute :price, :string, public?: true
    attribute :cost, :string, public?: true
  end

  @doc "Whether the reader may work on orders."
  def orders?(%{current_user: user}),
    do: AccessPermissions.match?(user, %{}, permissions: ["admin:dashboard:commerce:order"])

  @doc "What the cards, the feed, the steps and the parcel are drawn from."
  def entry(record, _state) do
    told = "#{record.margin} #{record.price} #{record.cost}"

    %{
      name: record.name,
      title: record.name,
      caption: record.name,
      value: told,
      sub: told,
      note: told,
      state: :connected,
      icon: "box",
      tone: :ok,
      at: "12:04",
      stops: [%{label: record.name, state: :now}]
    }
  end

  @doc "One heading for all."
  def group(_record), do: %{key: "all", label: "All"}

  @doc "Keeps the typed cells."
  def save(edits, %{current_user: user}) do
    for %{record: record, changes: changes} <- edits do
      record
      |> Ash.Changeset.for_update(:update, changes, actor: user, tenant: record.site_id)
      |> Ash.update!()
    end

    %{}
  end
end

defmodule MishkaCommerceWeb.Test.GatedDomain do
  @moduledoc false

  use Ash.Domain, validate_config_inclusion?: false

  resources do
    resource MishkaCommerceWeb.Test.Gated
  end
end

defmodule MishkaCommerceWeb.Test.GatedLive do
  @moduledoc "The gated table in the template of the session; what the table tells its page is sent to `test`."

  use Phoenix.LiveView

  @impl true
  def mount(_params, %{"user" => user, "template" => template, "test" => test}, socket),
    do: {:ok, assign(socket, user: user, template: template, test: test)}

  @impl true
  def handle_info(message, socket) do
    send(socket.assigns.test, {:page, message})
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.live_component
      module={MishkaGervaz.Table.Web.Live}
      id="gated"
      resource={MishkaCommerceWeb.Test.Gated}
      current_user={@user}
      template={@template}
    />
    """
  end
end
