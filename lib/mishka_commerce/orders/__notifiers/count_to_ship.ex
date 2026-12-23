# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Notifiers.CountToShip do
  @moduledoc """
  Keeps the number beside "Orders" in the admin menu: the orders of the store that wait to be packed, the same number as the tab "To
  ship". After an order is placed, moved, paid or ended, its store is counted once, after the commit, and the number is put in
  `MishkaCmsCore.Sidebar.Counts`. A master on All stores reads the sum of every store's.

  The numbers live in this node's memory, so the scheduled action `:system_count_to_ship` of `MishkaCommerce.Orders.Order` fills them
  for every store once a node starts (`count_all/0`).

  ## Telemetry

  `[:mishka_cms, :commerce_orders, :to_ship_counted]` after a store is counted, with `:site_id`; measurement `:orders`.
  """

  use Ash.Notifier

  alias Ash.Changeset
  alias Ash.Notifier.Notification
  alias MishkaCmsCore.Sidebar.Counts
  alias MishkaCommerce.Orders.{Order, OrderList}

  @key "commerce.orders"
  @moves [:state, :stage, :payment_state, :goes_on_unpaid_at]

  @impl true
  def notify(%Notification{action: %{type: type}, data: %{site_id: site_id}} = notification)
      when is_binary(site_id) do
    if type == :create or
         Enum.any?(@moves, &Changeset.changing_attribute?(notification.changeset, &1)),
       do: count(site_id)

    :ok
  end

  def notify(_another), do: :ok

  @doc "The key of the count in `MishkaCmsCore.Sidebar.Counts`."
  @spec key() :: String.t()
  def key, do: @key

  @doc "Counts the orders to ship of every store in one read. Returns the numbers by store."
  @spec count_all() :: %{String.t() => pos_integer()}
  def count_all do
    Order
    |> to_ship()
    |> Ash.Query.set_context(%{shared: %{private: %{multitenancy: :bypass_all}}})
    |> Ash.Query.select([:site_id])
    |> Ash.stream!(authorize?: false, batch_size: 1_000)
    |> Enum.frequencies_by(& &1.site_id)
    |> tap(&Enum.each(&1, fn {site_id, orders} -> put(site_id, orders) end))
  end

  @doc "Counts the orders to ship of `site_id` and puts the number beside the menu entry."
  @spec count(String.t()) :: non_neg_integer()
  def count(site_id) do
    orders = Order |> to_ship() |> Ash.count!(tenant: site_id, authorize?: false)
    put(site_id, orders)
    orders
  end

  defp to_ship(query),
    do: query |> OrderList.shown(%{}) |> OrderList.narrow(:lane, "to_ship")

  defp put(site_id, orders) do
    Counts.put(@key, orders, :plain, site_id)

    :telemetry.execute(
      [:mishka_cms, :commerce_orders, :to_ship_counted],
      %{orders: orders},
      %{site_id: site_id}
    )
  end
end
