# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.FlowReport do
  @moduledoc """
  How many orders wait at each step of a store's flow now, and how many arrived in the last 30 days.

  An order waits at the last step it reached, until it reaches the next. One that stands on a step that is off waits at the step
  before it. One that is cancelled, given back in full or a test waits nowhere. It is one grouped count over an index that holds
  only the orders that wait, and one over the arrivals of 30 days, so it stays quick however many orders there are.
  """

  use GuardedStruct

  require Ash.Query

  import Ecto.Query, only: [from: 2, exclude: 2]

  alias AshPostgres.DataLayer.Info
  alias MishkaCommerce.Orders.{Flow, Order, OrderEvent}

  @days 30

  guardedstruct enforce: true do
    dynamic_field :waiting, doc: "The orders that wait, by the key of the step."
    field :arrived, integer(), doc: "Those that reached the last step in the last 30 days."
  end

  @doc "The report of the store."
  @spec of(String.t()) :: t()
  def of(site_id) do
    waiting = site_id |> Flow.all() |> gathered(counts(site_id))
    {:ok, report} = builder(%{waiting: waiting, arrived: arrived(site_id)})
    report
  end

  defp counts(site_id) do
    {:ok, orders} =
      Order
      |> Ash.Query.filter(site_id == ^site_id and state in [:open, :on_hold])
      |> Ash.Query.filter(payment_state != :refunded and not test)
      |> Ash.Query.set_tenant(site_id)
      |> Ash.Query.data_layer_query()

    query =
      from(order in exclude(orders, :select),
        group_by: order.step_key,
        select: {order.step_key, count()}
      )

    Order |> Info.repo(:read) |> then(& &1.all(query)) |> Map.new()
  end

  @doc "The keys of the steps whose orders are counted at the step `key`: its own, and those of steps after it that are off."
  @spec standing(String.t(), String.t()) :: [String.t()]
  def standing(key, site_id) do
    {keys, _last_on} =
      site_id
      |> Flow.all()
      |> Enum.flat_map_reduce(nil, fn step, on ->
        at = if step.on?, do: step.key, else: on
        {if(at == key, do: [step.key], else: []), at}
      end)

    keys
  end

  defp gathered(steps, counts) do
    {waiting, _last_on} =
      Enum.reduce(steps, {%{}, nil}, fn step, {waiting, on} ->
        at = if step.on?, do: step.key, else: on
        {Map.update(waiting, at, counts[step.key] || 0, &(&1 + (counts[step.key] || 0))), at}
      end)

    waiting
  end

  defp arrived(site_id) do
    last = List.last(Flow.core())
    since = DateTime.add(DateTime.utc_now(), -@days, :day)

    OrderEvent
    |> Ash.Query.filter(kind == :step and step_key == ^last and at >= ^since and not test)
    |> Ash.count!(tenant: site_id, authorize?: false)
  end
end
