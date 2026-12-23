# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Unpaid do
  @moduledoc """
  How long a store waits for the first money of an order: a bank transfer, a payment that failed, an order that is paid when it is
  picked up. While the store ends such orders (`commerce.pay.keep_stock_unpaid`), it waits `commerce.orders.unpaid_days`. Then
  the job `:end_unpaid` of `MishkaCommerce.Orders.Order` ends the order as a person would, and its units are for sale again.

  It never ends an order of which money came, one on hold, one that is paid at the door, one made to be picked up that is
  packed, or a test. A store that turned the switch off meanwhile ends none: such an order waits until somebody cancels it.
  Money that comes later waits in "Needs you" (`MishkaCommerce.Pay.late/2`).
  """

  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Settings

  @switch "commerce.pay.keep_stock_unpaid"
  @days "commerce.orders.unpaid_days"

  @doc "How many days the store waits."
  @spec days(String.t()) :: pos_integer()
  def days(site_id), do: Settings.get(@days, site_id)

  @doc "Whether the store ends the orders that nobody pays."
  @spec ends?(String.t()) :: boolean()
  def ends?(site_id), do: Settings.get(@switch, site_id) == true

  @doc "Till when the store waits for the money of an order placed at `now`, or nil when it waits for ever."
  @spec until(map(), Snapshot.t(), DateTime.t()) :: DateTime.t() | nil
  def until(%{test: true}, _snapshot, _now), do: nil
  def until(_given, %{total_minor: 0}, _now), do: nil

  def until(%{site_id: site_id}, _snapshot, now),
    do: if(ends?(site_id), do: DateTime.add(now, days(site_id), :day))
end
