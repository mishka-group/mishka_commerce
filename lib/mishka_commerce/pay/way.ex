# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Way do
  @moduledoc """
  A way to pay in one store: whether its checkout offers it, and where it comes among the others. What it is
  called and what it asks the provider for is its plugin's (`MishkaCommerce.Plugin.PayWay`); a provider nobody
  described has one way with no `method`, its own page.

  The rows are made when the provider is connected (`keep/2`). The first one offered is picked already at the
  checkout. `:offer` is refused while the provider takes no payments, and `:move_up` and `:move_down` change two
  neighbours at once, with the store's rows locked, so two people who move ways leave one order.

  A write is announced as `commerce:pay_way:created|updated`, for one site too, and on the `payments` topic.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events],
    fragments: [MishkaCommerce.Resources.Fragments.PaymentPolicies]

  alias MishkaCommerce.Pay.Changes.MoveWay
  alias MishkaCommerce.Pay.Payment
  alias MishkaCommerce.Pay.Validations.OpenProvider
  alias MishkaCommerce.Plugin.PayWay

  postgres do
    table "mishka_commerce_pay_ways"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end

    custom_indexes do
      index [:site_id, :position]
    end
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:offer, :withhold, :move_up, :move_down, :move_to, :write_buyer_text]
  end

  actions do
    read :read do
      description "The store's ways to pay."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :in_order do
      description "The store's ways to pay, in the order a buyer sees them."
      prepare build(sort: [position: :asc, id: :asc])
    end

    create :system_keep do
      description "Makes the row of a way a connected provider brings, or leaves the one there is."
      accept [:provider, :method, :position]
      upsert? true
      upsert_identity :one_per_way
      upsert_fields []
    end

    update :offer do
      description "Offers it at the checkout."
      require_atomic? false
      accept []
      validate OpenProvider
      change set_attribute(:offered, true)
    end

    update :withhold do
      description "No longer offers it at the checkout."
      accept []
      change set_attribute(:offered, false)
    end

    update :move_up do
      description "Changes places with the way above it."
      require_atomic? false
      accept []
      change {MoveWay, to: :up}
    end

    update :move_down do
      description "Changes places with the way below it."
      require_atomic? false
      accept []
      change {MoveWay, to: :down}
    end

    update :move_to do
      description "Puts it at a place in the order, counted from 0. The ones between move by one."
      require_atomic? false
      accept []
      argument :to, :integer, allow_nil?: false, constraints: [min: 0]
      change {MoveWay, to: :place}
    end

    update :write_buyer_text do
      description "What a buyer who pays this way is told, at the checkout and in the order email. Nothing brings Commerce's own words back."
      accept [:buyer_text]
    end

    update :system_place do
      description "Writes the place of a way another one moved past."
      accept [:position]
    end
  end

  policies do
    policy action([:system_keep, :system_place]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["pay_way", [nil, :site_id], "created"]
    publish_all :create, ["area", "payments", "changed"]
    publish_all :update, ["pay_way", [nil, :site_id], "updated"]
    publish_all :update, ["area", "payments", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :provider, :string, allow_nil?: false, public?: true, constraints: [max_length: 60]

    attribute :method, :string do
      public? true
      constraints max_length: 60
      description "The provider's name of the way, or nothing for its own page."
    end

    attribute :position, :integer, allow_nil?: false, public?: true, constraints: [min: 0]
    attribute :offered, :boolean, allow_nil?: false, public?: true, default: true

    attribute :buyer_text, :string do
      public? true
      constraints max_length: 400
      description "What the buyer is told, when the store wrote its own."
    end

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    has_many :payments, Payment do
      source_attribute :provider
      destination_attribute :provider

      filter expr(
               site_id == parent(site_id) and sale? and
                 (is_nil(parent(method)) or way == parent(method))
             )
    end
  end

  aggregates do
    count :gone_through, :payments do
      public? true
      filter expr(status in [:paid, :partially_refunded, :refunded, :authorized])
    end

    count :failed, :payments do
      public? true
      filter expr(status == :failed)
    end
  end

  identities do
    identity :one_per_way, [:site_id, :provider, :method], nils_distinct?: false
  end

  @doc "Makes the rows of the ways `provider` brings the store and has none of yet, after the others."
  @spec keep(String.t(), String.t()) :: :ok | {:error, term()}
  def keep(provider, site_id) do
    opts = [tenant: site_id, authorize?: false]
    rows = Ash.read!(__MODULE__, opts)
    had = for %{provider: ^provider, method: method} <- rows, do: method
    next = rows |> Enum.map(&(&1.position + 1)) |> Enum.max(fn -> 0 end)

    (methods(provider, site_id) -- had)
    |> Enum.with_index(next)
    |> Enum.reduce_while(:ok, fn {method, position}, :ok ->
      attrs = %{provider: provider, method: method, position: position}

      case Ash.create(__MODULE__, attrs, [action: :system_keep] ++ opts) do
        {:ok, _way} -> {:cont, :ok}
        {:error, error} -> {:halt, {:error, error}}
      end
    end)
  end

  defp methods(provider, site_id) do
    case PayWay.of(provider, site_id) do
      [] -> if PayWay.described?(provider), do: [], else: [nil]
      ways -> Enum.map(ways, & &1.method)
    end
  end
end
