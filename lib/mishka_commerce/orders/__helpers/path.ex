# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Helpers.Path do
  @moduledoc """
  The way of one order along the steps of its store: which step comes next, and whether it may go there. It reads nothing and
  writes nothing.

  A step is anything with a `key`, a `label` and `on?`, in the order of the flow. An order that is picked up has no Shipped. An order can stand on a
  step that is off: it goes on from that place.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.Shapes

  @cleared [:paid, :held, :on_delivery, :part_paid, :partly_refunded]

  @type step :: %{
          :key => String.t(),
          :label => String.t(),
          :on? => boolean(),
          optional(atom()) => any()
        }
  @type order :: %{
          :step_key => String.t(),
          :state => atom(),
          :payment_state => atom(),
          :delivery => map() | nil,
          optional(atom()) => any()
        }

  @typedoc "Where to: the next step, the one before, or any later one."
  @type how :: :next | :back | :any

  @doc "Whether the money of an order lets it go on: it is there, held on the card, or paid at the door."
  @spec cleared?(order()) :: boolean()
  def cleared?(%{payment_state: state}), do: state in @cleared

  @doc "The steps this order goes through, and the one it stands on even when it is off."
  @spec of([step()], order()) :: [step()]
  def of(steps, order) do
    Enum.filter(steps, &(&1.key == order.step_key or (&1.on? and goes?(&1, order))))
  end

  defp goes?(%{key: "shipped"}, order), do: not pickup?(order)
  defp goes?(_step, _order), do: true

  @doc "Whether the buyer picks it up."
  @spec pickup?(%{:delivery => map() | nil, optional(atom()) => any()}) :: boolean()
  def pickup?(%{delivery: delivery}), do: Shapes.at(delivery, :pickup_point_id) != nil

  @doc "The step after the one the order stands on, or nil at the last."
  @spec next([step()], order()) :: step() | nil
  def next(steps, order), do: steps |> of(order) |> later(order) |> List.first()

  @doc "Whether `key` is the last step of this order."
  @spec last?([step()], order(), String.t()) :: boolean()
  def last?(steps, order, key), do: steps |> of(order) |> List.last() |> Map.fetch!(:key) == key

  @doc """
  Whether the order may go to the step `key`: `{:ok, step}`, `:there` when it is there already, or a sentence that says why
  not.
  """
  @spec plan(how(), [step()], order(), String.t()) ::
          {:ok, step()} | :there | {:refuse, String.t()}
  def plan(:back, steps, %{step_key: at} = order, at), do: back(steps, order)
  def plan(:back, _steps, _order, _from), do: {:refuse, moved()}
  def plan(_on, _steps, %{step_key: at}, at), do: :there

  def plan(how, steps, order, key) do
    with :ok <- free(order, how),
         :ok <- paid(order, key) do
      ahead(how, steps |> of(order) |> later(order), key)
    end
  end

  defp later(path, %{step_key: at}),
    do: path |> Enum.drop_while(&(&1.key != at)) |> Enum.drop(1)

  defp free(%{state: :on_hold}, _how),
    do: {:refuse, gettext("This order is on hold. Release it first.")}

  defp free(%{state: :ended}, _how), do: {:refuse, gettext("This order is cancelled.")}
  defp free(_order, _how), do: :ok

  defp paid(order, key) do
    cond do
      cleared?(order) -> :ok
      key == "paid" -> {:refuse, gettext("The money brings an order to this step, nobody else.")}
      true -> {:refuse, gettext("This order is not paid yet.")}
    end
  end

  defp ahead(:next, [%{key: key} = step | _later], key), do: {:ok, step}

  defp ahead(:next, [next | _later], _key),
    do: {:refuse, gettext("The next step of this order is {$step}.", step: next.label)}

  defp ahead(:next, [], _key), do: {:refuse, moved()}

  defp ahead(:any, later, key) do
    case Enum.find(later, &(&1.key == key)) do
      nil -> {:refuse, moved()}
      step -> {:ok, step}
    end
  end

  defp back(steps, order) do
    before = steps |> of(order) |> Enum.take_while(&(&1.key != order.step_key))

    case {free(order, :back), List.last(before)} do
      {:ok, %{key: "placed"}} -> {:refuse, first()}
      {:ok, nil} -> {:refuse, first()}
      {:ok, step} -> {:ok, step}
      {refused, _step} -> refused
    end
  end

  defp first, do: gettext("The money brought the order here, so it does not go back.")

  defp moved, do: gettext("Somebody moved this order meanwhile. Look at it again.")
end
