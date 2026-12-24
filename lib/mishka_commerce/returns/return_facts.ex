# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.ReturnFacts do
  @moduledoc """
  A return as plugins and Automation are told of it: what comes back, why, and what for. There is no name and no word a person wrote.
  Who has to know more reads the return by its `id`.
  """

  use GuardedStruct

  alias MishkaCommerce.Events
  alias MishkaCommerce.Orders.{Facts, Order}

  guardedstruct do
    field :id, String.t()
    field :order_id, String.t(), enforce: true
    field :state, atom(), enforce: true
    field :reason, String.t(), enforce: true
    field :faulty, boolean(), default: false
    field :wants, atom(), enforce: true
    field :way_back, String.t(), enforce: true
    field :asked_by, atom()
    field :late, boolean(), default: false
    field :items, Money.t()
    field :test, boolean(), default: false

    sub_field :lines, list(struct()), structs: true, default: [] do
      field :product_id, String.t()
      field :variant_id, String.t()
      field :sku, String.t()
      field :quantity, integer(), enforce: true
      field :amount, Money.t(), enforce: true
    end
  end

  @same [
    :id,
    :order_id,
    :state,
    :reason,
    :faulty,
    :wants,
    :way_back,
    :asked_by,
    :items,
    :test
  ]
  @line [:product_id, :variant_id, :sku, :quantity, :amount]

  @doc "The facts of a stored return, its lines read when they are not there."
  @spec of(struct()) :: t()
  def of(%{site_id: site_id} = return) do
    %{lines: lines} = Ash.load!(return, :lines, tenant: site_id, authorize?: false, lazy?: true)

    {:ok, facts} =
      return
      |> filled(@same)
      |> Map.merge(%{late: late?(return), lines: Enum.map(lines, &filled(&1, @line))})
      |> builder()

    facts
  end

  defp late?(%{day: day, days: days}), do: is_nil(day) or day > days

  defp filled(row, names),
    do: row |> Map.take(names) |> Map.reject(fn {_name, value} -> is_nil(value) end)

  @doc "What a notice about a return has."
  @spec payload(struct()) :: map()
  def payload(return), do: %{return: of(return)}

  @doc "The news of a settled return: that money or store credit went to the buyer. Nothing when another one was sent."
  @spec settled_news(struct()) :: [{String.t(), map()}]
  def settled_news(%{given: %Money{} = given, order_id: order_id, site_id: site_id} = return) do
    if Money.positive?(given) do
      order = Ash.get!(Order, order_id, tenant: site_id, authorize?: false)
      [{Events.refund_sent(), %{order: Facts.of(order), amount: given, return_id: return.id}}]
    else
      []
    end
  end

  def settled_news(_another_one), do: []

  @doc "What the question before a yes has."
  @spec asked(Ash.Changeset.t(), map() | nil) :: {:ok, map()}
  def asked(%{data: return}, _actor), do: {:ok, payload(return)}
end
