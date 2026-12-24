# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Helpers.Path do
  @moduledoc """
  The way of one order along the steps of its store: which step comes next, and whether it may go there. It reads nothing and
  writes nothing.

  A step is anything with a `key`, a `label` and `on?`, in the order of the flow. An order that is picked up has no Shipped. An order can stand on a
  step that is off: it goes on from that place. What was shipped can be delivered, whatever became of its money since.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.Shapes

  @cleared [:paid, :held, :on_delivery]
  @by_parcels ~w(packed shipped delivered)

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
          :total => Money.t(),
          :paid => Money.t(),
          :goes_on_unpaid_at => DateTime.t() | nil,
          :delivery => map() | nil,
          optional(atom()) => any()
        }

  @typedoc "Where to: the next step, the one before, any later one, or where its parcels are."
  @type how :: :next | :back | :any | :follow

  @doc """
  Whether the money of an order lets it go on: all of it came, is held on the card, or is paid at the door. That a part went back
  again keeps nothing. Of an order that is paid in part a person has to say that it goes on.
  """
  @spec cleared?(order()) :: boolean()
  def cleared?(%{payment_state: state}) when state in @cleared, do: true

  def cleared?(%{payment_state: state} = order) when state in [:part_paid, :partly_refunded],
    do: order.goes_on_unpaid_at != nil or Money.zero?(missing(order))

  def cleared?(_nothing_came), do: false

  @doc "What of the total never came."
  @spec missing(order()) :: Money.t()
  def missing(%{total: total, paid: paid}), do: Amount.left(total, paid)

  @doc "The steps this order goes through, and the one it stands on even when it is off."
  @spec of([step()], order()) :: [step()]
  def of(steps, order) do
    Enum.filter(steps, &(&1.key == order.step_key or (&1.on? and goes?(&1, order))))
  end

  defp goes?(%{key: "packed"}, order), do: not handed?(order)
  defp goes?(%{key: "shipped"}, order), do: not pickup?(order) and not handed?(order)
  defp goes?(_step, _order), do: true

  @doc "Whether the store made it for a buyer who has it already, so that its money is all it waits for."
  @spec handed?(order()) :: boolean()
  def handed?(%{channel: :admin, delivery: nil, ship_to: nil}), do: true
  def handed?(_another), do: false

  @doc "The steps a parcel brings an order to, first to last."
  @spec by_parcels() :: [String.t()]
  def by_parcels, do: @by_parcels

  @doc "Whether the buyer picks it up."
  @spec pickup?(%{:delivery => map() | nil, optional(atom()) => any()}) :: boolean()
  def pickup?(%{delivery: delivery}), do: Shapes.at(delivery, :pickup_point_id) != nil

  @stages %{
    "placed" => :placed,
    "paid" => :paid,
    "packed" => :packed,
    "shipped" => :shipped,
    "delivered" => :delivered
  }

  @doc "The last of the core's own steps up to `key`, whatever steps of the store stand between them."
  @spec stage([step()], String.t()) :: atom()
  def stage(steps, key) do
    {reached, _later} = Enum.split(steps, Enum.find_index(steps, &(&1.key == key)) + 1)
    reached |> Enum.reverse() |> Enum.find_value(:placed, &@stages[&1.key])
  end

  @order [:placed, :paid, :packed, :shipped, :delivered]

  @doc """
  The stages the order came past since it stood at `before`, the one it is at included: one a courier brought from Paid to
  Delivered was shipped too. An order that is picked up never is.
  """
  @spec reached(struct(), atom()) :: [atom()]
  def reached(%{stage: now} = order, before) do
    from = Enum.find_index(@order, &(&1 == before)) + 1
    to = Enum.find_index(@order, &(&1 == now))
    past = Enum.slice(@order, from..to//1)
    if pickup?(order), do: past -- [:shipped], else: past
  end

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

  def plan(:follow, steps, order, key) do
    with :ok <- free(order) do
      case Enum.find(steps, &(&1.key == key)) do
        nil -> {:refuse, moved()}
        step -> {:ok, step}
      end
    end
  end

  def plan(how, steps, order, key) do
    with :ok <- free(order),
         :ok <- paid(order, key, steps) do
      ahead(how, steps |> of(order) |> later(order), key)
    end
  end

  defp later(path, %{step_key: at}),
    do: path |> Enum.drop_while(&(&1.key != at)) |> Enum.drop(1)

  @doc "Whether the order can move at all, whatever its money: it is not on hold and not over."
  @spec free(%{:state => atom(), optional(atom()) => any()}) :: :ok | {:refuse, String.t()}
  def free(%{state: :on_hold}),
    do: {:refuse, gettext("This order is on hold. Release it first.")}

  def free(%{state: :ended}), do: {:refuse, gettext("This order is canceled.")}
  def free(_order), do: :ok

  @doc "Whether the order may be packed and sent now: it is free, and its money lets it go."
  @spec may_go([step()], order()) :: :ok | {:refuse, String.t()}
  def may_go(steps, order) do
    with :ok <- free(order), do: paid(order, "packed", steps)
  end

  @doc """
  Which way an order goes to stand where its parcels are, at the core step `key`, or at none of them (`nil`): on to that step, back to the one before the first
  step that is not true any more, or `:there`. A step of the store itself between two of them is kept.
  """
  @spec towards([step()], order(), String.t() | nil) :: {:on | :back, step()} | :there
  def towards(steps, %{step_key: at} = order, key) do
    path = of(steps, order)
    here = Enum.find_index(path, &(&1.key == at))
    there = Enum.find_index(path, &(&1.key == key))
    too_far = Enum.drop_while(@by_parcels, &(key != nil and &1 != key)) -- [key]
    first = Enum.find_index(path, &(&1.key in too_far))

    cond do
      there != nil and there > here -> {:on, Enum.at(path, there)}
      first != nil and first <= here -> {:back, Enum.at(path, first - 1)}
      true -> :there
    end
  end

  defp paid(order, key, steps) do
    cond do
      cleared?(order) or left?(steps, order) -> :ok
      order.payment_state == :refunded -> {:refuse, money_back()}
      order.payment_state in [:part_paid, :partly_refunded] -> {:refuse, short(order)}
      key == "paid" -> {:refuse, gettext("The money brings an order to this step, nobody else.")}
      true -> {:refuse, gettext("This order is not paid yet.")}
    end
  end

  defp money_back,
    do: gettext("All its money went back to the buyer, so nothing of it is to be sent.")

  defp left?(steps, %{step_key: at}) do
    steps |> Enum.map(& &1.key) |> Enum.drop_while(&(&1 != "shipped")) |> Enum.member?(at)
  end

  defp short(%{total: total} = order) do
    gettext(
      "{$missing} of {$total} is not paid yet. Somebody who works on payments can let it go on.",
      missing: Amount.words(missing(order)),
      total: Amount.words(total)
    )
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

    case {free(order), List.last(before)} do
      {:ok, %{key: "placed"}} -> {:refuse, first()}
      {:ok, nil} -> {:refuse, first()}
      {:ok, step} -> {:ok, step}
      {refused, _step} -> refused
    end
  end

  defp first, do: gettext("The money brought the order here, so it does not go back.")

  defp moved, do: gettext("Somebody moved this order meanwhile. Look at it again.")
end
