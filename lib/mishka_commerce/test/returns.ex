# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Returns do
  @moduledoc """
  The verbs of a test about returns (`MishkaCommerce.Test.World`), beside those of `MishkaCommerce.Test.Sales` and `Parcels`:

      import MishkaCommerce.Test.Returns

      world
      |> bought(:order, mug: 2)
      |> arrives(:order)
      |> buyer_asks(:back, :order, mug: 1)
      |> does_return(:approve, :back)
      |> does_return(:receive, :back)
      |> settles(:back)
      |> assert_return(:back, state: :settled)

  A return is kept under the name it is asked for as.
  """

  import ExUnit.Assertions
  import MishkaCommerce.Test.World

  alias MishkaCommerce.{Amount, Returns}
  alias MishkaCommerce.Test.{Sales, World}

  @doc "All of the order is packed, sent, and with its buyer."
  @spec arrives(World.t(), atom()) :: World.t()
  def arrives(world, order),
    do: Enum.reduce(["packed", "shipped", "delivered"], world, &Sales.moves(&2, order, &1))

  @doc "The buyer asks, on the page of their order, to send `pieces` back (`mug: 1`, by the reference of the line). `facts` are those of the action."
  @spec buyer_asks(World.t(), atom(), atom(), keyword(), keyword()) :: World.t()
  def buyer_asks(world, name, order, pieces, facts \\ []) do
    act(world, "the buyer sends #{order} back", fn world ->
      order = Sales.now(world, order)
      order |> Returns.ask(given(order, pieces, facts)) |> keep(world, name)
    end)
    |> kept(name)
  end

  @doc "The person writes down that `pieces` of the order come back."
  @spec seller_asks(World.t(), atom(), atom(), keyword(), keyword()) :: World.t()
  def seller_asks(world, name, order, pieces, facts \\ []) do
    act(world, "writes down that #{order} comes back", fn world ->
      order = Sales.now(world, order)
      {pieces, given} = order |> given(pieces, facts) |> Map.pop!(:pieces)
      order.id |> MishkaCommerce.ask_return(pieces, given, as(world)) |> keep(world, name)
    end)
    |> kept(name)
  end

  defp given(%{lines: lines}, pieces, facts) do
    ids = Map.new(lines, &{to_string(&1.reference), &1.id})
    pieces = for {line, units} <- pieces, do: %{line_id: ids[to_string(line)], quantity: units}
    %{reason: "mistake"} |> Map.merge(Map.new(facts)) |> Map.put(:pieces, pieces)
  end

  defp keep({:ok, return} = answer, world, name) do
    Process.put({__MODULE__, site_id(world), name}, return)
    answer
  end

  defp keep(refused, _world, _name), do: refused

  defp kept(world, name) do
    case Process.delete({__MODULE__, site_id(world), name}) do
      nil -> world
      return -> thing(world, name, return)
    end
  end

  @doc "The person does `action` to the return kept under `name`, such as `:approve`."
  @spec does_return(World.t(), atom(), atom(), map()) :: World.t()
  def does_return(world, action, name, input \\ %{}) do
    act(world, "#{action} of #{name}", fn world ->
      Ash.update(thing(world, name), input, [action: action] ++ as(world))
    end)
  end

  @doc "The person gives the buyer what the return is for."
  @spec settles(World.t(), atom()) :: World.t()
  def settles(world, name) do
    act(world, "settles #{name}", fn world ->
      MishkaCommerce.settle_return(thing(world, name).id, as(world))
    end)
  end

  @doc "The return as it is in the table now, with its lines and its credit notes."
  @spec returned(World.t(), atom()) :: struct()
  def returned(world, name) do
    MishkaCommerce.get_return!(thing(world, name).id,
      load: [:lines, :credit_notes],
      tenant: site_id(world),
      authorize?: false
    )
  end

  @doc "The return has these facts now, an amount as text with a point: `state: :settled, given: \"10.00\"`."
  @spec assert_return(World.t(), atom(), keyword()) :: World.t()
  def assert_return(world, name, facts) do
    return = returned(world, name)
    assert Map.new(facts) == Map.new(facts, fn {fact, _wanted} -> {fact, plain(return, fact)} end)
    world
  end

  defp plain(return, fact) do
    case Map.fetch!(return, fact) do
      %Money{} = amount -> Amount.plain(amount)
      value -> value
    end
  end
end
