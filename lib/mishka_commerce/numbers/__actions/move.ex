# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Actions.Move do
  @moduledoc """
  Moves the totals of the day and of the hour as an order moved (`MishkaCommerce.Orders.Signals`), in the transaction of the
  order. A test order moves nothing.

  The row of the day is written first and holds everybody else who moves that day until the order is written, so the night that
  repairs a day (`MishkaCommerce.Numbers.Rebuilding`) never counts beside one that is moving it.
  """

  use Ash.Resource.Actions.Implementation

  alias MishkaCommerce.Helpers.{Days, TimeZones}
  alias MishkaCommerce.Numbers.{DayTotal, HourTotal}
  alias MishkaCommerce.Orders.Signals.{OrderMoney, OrderPlaced, OrderSold}

  @impl true
  def run(%{arguments: %{signal: %{test: true}}}, _opts, _context), do: :ok

  def run(%{arguments: %{signal: %{at: at} = signal}}, _opts, %{tenant: site_id}) do
    {day, clock} = Days.shown(at, TimeZones.of(site_id))
    moment = %{day: day, clock: clock, currency: currency(signal)}
    adds = signal |> adds() |> Map.merge(moment)

    with {:ok, _day} <- added(DayTotal, adds, site_id),
         {:ok, _hour} <- added(HourTotal, adds, site_id),
         do: :ok
  end

  defp adds(%OrderPlaced{}), do: %{placed: 1}

  defp adds(%OrderMoney{more_paid: paid, more_refunded: refunded}),
    do: %{sales: Money.sub!(paid, refunded), refunds: refunded}

  defp adds(%OrderSold{} = signal),
    do:
      Map.take(signal, [:orders, :units, :total, :items, :discount, :delivery_price, :tax_total])

  defp currency(%OrderMoney{paid: %{currency: currency}}), do: to_string(currency)
  defp currency(%{total: %{currency: currency}}), do: to_string(currency)

  defp added(resource, adds, site_id) do
    resource
    |> Ash.Changeset.for_create(
      :system_add,
      Map.take(adds, [:currency | resource.at() ++ resource.adds()]),
      tenant: site_id,
      authorize?: false
    )
    |> Ash.create()
  end
end
