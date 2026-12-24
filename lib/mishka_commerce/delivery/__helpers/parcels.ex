# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Helpers.Parcels do
  @moduledoc """
  What the parcels of an order come to: which pieces nobody packed yet, and which step of the order they stand for. It reads nothing and writes nothing.

  A parcel that was opened again counts for nothing. One that is lost or came back did leave, so its order stays Shipped: what is done about it is a
  decision of a person.
  """

  @typedoc "A line of an order, as far as a parcel asks."
  @type line :: %{
          :id => String.t(),
          :quantity => pos_integer(),
          :delivered => boolean(),
          optional(atom()) => any()
        }

  @doc "The parcels that count: all but those that were opened again."
  @spec there([struct()]) :: [struct()]
  def there(shipments), do: Enum.reject(shipments, &(&1.state == :opened))

  @doc "How many pieces of each line are in no parcel, by the line's id. A line that is not sent, such as a file, is not in it."
  @spec left([line()], [struct()]) :: %{String.t() => integer()}
  def left(lines, shipments) do
    packed =
      for %{lines: packed} <- there(shipments), line <- packed, reduce: %{} do
        sums -> Map.update(sums, line.order_line_id, line.quantity, &(&1 + line.quantity))
      end

    for %{delivered: true} = line <- lines,
        into: %{},
        do: {line.id, line.quantity - Map.get(packed, line.id, 0)}
  end

  @doc "Whether something of the order goes in a parcel at all."
  @spec sent?([line()]) :: boolean()
  def sent?(lines), do: Enum.any?(lines, & &1.delivered)

  @doc "The step the parcels brought their order to, nil while a piece of it is in none."
  @spec step([line()], [struct()]) :: String.t() | nil
  def step(lines, shipments) do
    states = shipments |> there() |> Enum.map(& &1.state)

    cond do
      states == [] or lines |> left(shipments) |> Enum.any?(fn {_id, units} -> units > 0 end) ->
        nil

      :packed in states ->
        "packed"

      Enum.all?(states, &(&1 == :delivered)) ->
        "delivered"

      true ->
        "shipped"
    end
  end

  @doc "What a parcel weighs with its box, nil when one of its lines says no weight."
  @spec weight([map()], map() | nil) :: pos_integer() | nil
  def weight(lines, box) do
    if lines == [] or Enum.any?(lines, &is_nil(&1.weight_grams)) do
      nil
    else
      grams =
        Enum.sum_by(lines, &(&1.weight_grams * &1.quantity)) + ((box && box.weight_grams) || 0)

      if grams > 0, do: grams
    end
  end
end
