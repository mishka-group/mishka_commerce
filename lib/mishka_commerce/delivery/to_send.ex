# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.ToSend do
  @moduledoc """
  An order as whoever packs it sees it: the rows of `MishkaCommerce.Orders.Order` under the permission of deliveries, with what is in it, where it goes and its parcels, and
  with no price, no email and no phone. It is the list of the page Fulfilment, which writes nothing here: parcels are written through
  `MishkaCommerce.Delivery.Shipment` and an own step of the store through the order.

  ## The lanes

  They are the tabs of the page Orders under names of the packing table, so both count the same rows (`MishkaCommerce.Orders.OrderList.under/1`).

  | Lane | Orders |
  |---|---|
  | `pick` | to ship, before the last own step a store has between Paid and Packed. A store with no own step there has no such lane |
  | `pack` | the rest of those to ship |
  | `waits` | packed: they wait for the courier, or for the buyer who fetches them |
  | `road` | on the way |
  | `there` | delivered, the last 30 days |
  | `hold` | on hold, or packed when all its money went back: nobody sends it |

  A test order is in no lane.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    fragments: [
      MishkaCommerce.Orders.Fragments.LetsGo,
      MishkaCommerce.Delivery.Fragments.ToSendTable,
      MishkaCommerce.Resources.Fragments.DeliveryPolicies
    ]

  import Ash.Expr

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Helpers
  alias MishkaCommerce.Delivery.Calculations.{ToPack, WeightUnit}
  alias MishkaCommerce.Delivery.Shipment
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Orders.{Flow, OrderList}

  @lanes ~w(pick pack waits road there hold)
  @there_days 30

  postgres do
    table "mishka_commerce_orders"
    repo Application.compile_env!(:mishka_cms_core, :repo)
    migrate? false
  end

  actions do
    read :read do
      description "The store's orders, to pack and to send."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :number, :string, public?: true
    attribute :test, :boolean, public?: true
    attribute :customer_name, :string, public?: true, sensitive?: true

    attribute :state, :atom,
      public?: true,
      constraints: [one_of: [:open, :on_hold, :done, :ended]]

    attribute :stage, :atom,
      public?: true,
      constraints: [one_of: [:placed, :paid, :packed, :shipped, :delivered]]

    attribute :step_key, :string, public?: true
    attribute :step_since, :utc_datetime_usec, public?: true
    attribute :placed_at, :utc_datetime_usec, public?: true
    attribute :paid_at, :utc_datetime_usec, public?: true
    attribute :pack_first, :boolean, public?: true
    attribute :hold_reason, :string, public?: true
    attribute :held_for, :atom, public?: true, constraints: [one_of: [:person, :risk]]
    attribute :payment_state, :atom
    attribute :goes_on_unpaid_at, :utc_datetime_usec
    attribute :paid, Amount
    attribute :total, Amount
    attribute :ship_to, :map, sensitive?: true
    attribute :delivery, :map
  end

  relationships do
    has_many :parcels, Shipment do
      public? true
      destination_attribute :order_id
      filter expr(state != :opened)
      sort part: :asc
    end
  end

  calculations do
    calculate :to_pack, :map, ToPack do
      public? true
      sensitive? true

      description "Its pieces, where it goes and how, as `MishkaCommerce.Delivery.Calculations.ToPack` says."
    end

    calculate :weight_unit, :atom, WeightUnit, public?: true

    calculate :found_by, :boolean do
      description "Whether `text` is in its number, in the name or the city of its buyer, or in the name or the SKU of a piece."
      argument :text, :string, allow_nil?: false, constraints: [max_length: 200]

      calculation expr(
                    contains(string_downcase(number), string_downcase(^arg(:text))) or
                      contains(string_downcase(customer_name), string_downcase(^arg(:text))) or
                      fragment(
                        "position(lower(?) in lower(coalesce(? ->> 'city', ''))) > 0",
                        ^arg(:text),
                        ship_to
                      ) or
                      fragment(
                        "EXISTS (SELECT 1 FROM mishka_commerce_order_lines AS l WHERE l.order_id = ? AND position(lower(?) in lower(concat_ws(' ', l.name, l.sku))) > 0)",
                        id,
                        ^arg(:text)
                      )
                  )
    end
  end

  identities do
    identity :one_per_store, [:id]
  end

  @doc "The lanes of the page, in their order."
  @spec lanes() :: [String.t()]
  def lanes, do: @lanes

  @doc "What the orders in a lane have in common, in the store `site_id` or, with nil, in every one."
  @spec in_lane(String.t(), String.t() | nil) :: Ash.Expr.t()
  def in_lane("pick", site_id), do: expr(^to_ship() and step_key in ^before_the_last(site_id))
  def in_lane("pack", site_id), do: expr(^to_ship() and step_key not in ^before_the_last(site_id))
  def in_lane("waits", _site_id), do: expr(^OrderList.under("packed") and not test)
  def in_lane("road", _site_id), do: expr(^OrderList.under("on_its_way") and not test)

  def in_lane("there", _site_id) do
    expr(^OrderList.under("delivered") and not test and step_since > ago(^@there_days, :day))
  end

  def in_lane("hold", _site_id) do
    expr(
      not test and
        (^OrderList.under("on_hold") or
           (state == :open and stage == :packed and payment_state == :refunded))
    )
  end

  @doc "The orders that are to be picked and packed."
  @spec to_ship() :: Ash.Expr.t()
  def to_ship, do: expr(^OrderList.under("to_ship") and not test)

  @names Map.new(@lanes, &{&1, String.to_atom(&1)})

  @doc "How many orders `user` may read are in every lane, in one read."
  @spec counts(map()) :: %{String.t() => non_neg_integer()}
  def counts(%{site_id: site_id} = user) do
    asked =
      for {lane, name} <- @names,
          do: {name, :count, query: [filter: in_lane(lane, site_id)]}

    counted =
      __MODULE__
      |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(user))
      |> Ash.aggregate!(asked, Reader.opts(user))

    Map.new(@names, fn {lane, name} -> {lane, counted[name]} end)
  end

  @doc "Whether the store has a step of its own between Paid and Packed, so its orders are picked first."
  @spec picks?(String.t() | nil) :: boolean()
  def picks?(site_id), do: before_the_last(site_id) != []

  defp before_the_last(nil), do: []

  defp before_the_last(site_id) do
    site_id
    |> Flow.steps()
    |> Enum.map(& &1.key)
    |> Enum.drop_while(&(&1 != "paid"))
    |> Enum.take_while(&(&1 != "packed"))
    |> Enum.drop(-1)
  end

  @doc "What a person typed to find an order, as `found_by` takes it, nil for nothing."
  @spec sought(String.t()) :: String.t() | nil
  def sought(text) do
    case text |> String.trim() |> String.trim_leading("#") |> String.slice(0, 200) do
      "" -> nil
      text -> Helpers.sought(text)
    end
  end
end
