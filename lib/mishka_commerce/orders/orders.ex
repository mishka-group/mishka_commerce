# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders do
  @moduledoc """
  What the rest of Commerce asks about orders and tells them, as the system: the shipments, the returns, the emails, the
  storefront. What a person of the store does goes through the domain as that person (`MishkaCommerce.move_order/3`).

      :ok = Orders.reached(order_id, "shipped", site_id)

      Orders.progress(order)
      #=> [%{key: "placed", label: "Placed", at: ~U[...]}, %{key: "packed", label: "Packed", at: nil}, ...]

  An order is written only by `MishkaCommerce.Orders.Placing`, for an attempt to pay or by hand.

  ## Telemetry

  `[:mishka_cms, :commerce_orders, :placed]`, as `MishkaCommerce.Orders.Placing` says.
  """

  require Ash.Query

  alias MishkaCommerce.Orders.{Flow, FlowStep, Order, OrderEvent}
  alias MishkaCommerce.Orders.Helpers.Path

  @typedoc "A step as a buyer follows it: `at` is when their order reached it, nil while it did not."
  @type stop :: %{key: String.t(), label: String.t(), at: DateTime.t() | nil}

  @doc """
  Says that something outside brought the order to the step `key`: a parcel was packed, handed over, delivered. It passes any step
  before it, asks the plugins, and changes nothing when the order is there or further.
  """
  @spec reached(String.t(), String.t(), String.t()) :: :ok | {:error, term()}
  def reached(order_id, key, site_id) do
    order = Ash.get!(Order, order_id, tenant: site_id, authorize?: false)

    if passed?(order, key) do
      :ok
    else
      order
      |> Ash.update(%{to: key}, action: :system_reach, tenant: site_id, authorize?: false)
      |> case do
        {:ok, _order} -> :ok
        {:error, error} -> {:error, error}
      end
    end
  end

  defp passed?(order, key) do
    keys = order |> Flow.steps_with() |> Enum.map(& &1.key)
    at = Enum.find_index(keys, &(&1 == order.step_key))
    asked = Enum.find_index(keys, &(&1 == key))
    asked != nil and asked <= at
  end

  @doc "The steps this order goes through, first to last, with the one it stands on."
  @spec path(Order.t()) :: [FlowStep.t()]
  def path(order), do: order |> Flow.steps_with() |> Path.of(order)

  @doc "The step a person moves the order to next, or nil at the last."
  @spec next(Order.t()) :: FlowStep.t() | nil
  def next(order), do: order |> Flow.steps_with() |> Path.next(order)

  @doc "How far an order is, as its buyer sees it: the steps the store shows them, and when it reached each."
  @spec progress(Order.t()) :: [stop()]
  def progress(order) do
    for %{buyer_sees: true} = stop <- stops(order), do: Map.take(stop, [:key, :label, :at])
  end

  @doc "Every step of the order for who works on it, with when it was reached and whether the buyer sees it."
  @spec stops(Order.t()) :: [
          %{
            key: String.t(),
            label: String.t(),
            at: DateTime.t() | nil,
            reached: boolean(),
            buyer_sees: boolean()
          }
        ]
  def stops(%{id: id, site_id: site_id} = order) do
    times =
      OrderEvent
      |> Ash.Query.filter(order_id == ^id and kind in [:placed, :step])
      |> Ash.Query.sort(at: :asc)
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Map.new(&{&1.step_key, &1.at})

    path = path(order)
    {_reached, ahead} = Enum.split(path, Enum.find_index(path, &(&1.key == order.step_key)) + 1)
    ahead = MapSet.new(ahead, & &1.key)

    Enum.map(path, fn %{key: key, label: label, buyer_sees: seen?} ->
      reached? = key not in ahead

      %{
        key: key,
        label: label,
        at: if(reached?, do: times[key]),
        reached: reached?,
        buyer_sees: seen?
      }
    end)
  end
end
