# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.Bought do
  @moduledoc """
  Writes the lines of an order with it, and the first line of its history: that it was placed, and by whom.

  A line keeps the look it is sold with. One that came without gets the look its variant has now.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Catalogue.{Look, Looks}
  alias MishkaCommerce.Orders.Changes.Happened
  alias MishkaCommerce.Orders.OrderLine

  @line [
    :reference,
    :product_id,
    :variant_id,
    :name,
    :variant_name,
    :sku,
    :kind,
    :image,
    :look,
    :option_values,
    :product_data,
    :variant_data,
    :custom,
    :weight_grams,
    :delivered,
    :quantity,
    :unit,
    :discount,
    :tax,
    :total
  ]

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    changeset
    |> Changeset.force_change_attribute(:units, units(changeset))
    |> Changeset.after_action(fn changeset, order ->
      about = Map.merge(done_by(order, actor), %{at: order.placed_at, facts: facts(changeset)})

      with :ok <- lines(order, Changeset.get_argument(changeset, :lines)),
           {:ok, _event} <- Happened.write(order, :placed, about),
           do: {:ok, order}
    end)
  end

  @doc "How many things are in the lines the action is given."
  @spec units(Changeset.t()) :: non_neg_integer()
  def units(changeset),
    do:
      changeset
      |> Changeset.get_argument(:lines)
      |> List.wrap()
      |> Enum.sum_by(&Map.get(&1, :quantity, 0))

  defp done_by(%{channel: :checkout}, _nobody), do: %{by: :buyer}
  defp done_by(_order, actor), do: Happened.done_by(actor)

  defp facts(changeset) do
    case Changeset.get_argument(changeset, :no_discount) do
      nil -> %{}
      sentence -> %{"no_discount" => sentence}
    end
  end

  @doc "Writes the lines that are not in the table yet, each at its place in `lines`."
  @spec lines(struct(), [map()]) :: :ok | {:error, term()}
  def lines(%{id: id, site_id: site_id, placed_at: at}, lines) do
    lines
    |> looked(site_id)
    |> Enum.with_index()
    |> Enum.reject(fn {line, _place} -> is_map_key(line, :id) end)
    |> Enum.map(fn {line, place} ->
      line
      |> Map.take(@line)
      |> Map.merge(%{order_id: id, position: place, placed_at: at})
    end)
    |> Ash.bulk_create(OrderLine, :system_write,
      tenant: site_id,
      authorize?: false,
      return_errors?: true
    )
    |> case do
      %{status: :success} -> :ok
      %{errors: errors} -> {:error, Ash.Error.to_error_class(errors)}
    end
  end

  defp looked(lines, site_id) do
    facts =
      Looks.facts(for(%{product_id: id} = line <- lines, id && !line[:look], do: id), site_id)

    Enum.map(lines, &Map.put(plain(&1), :look, look(&1, facts)))
  end

  defp plain(%_struct{} = line), do: Map.from_struct(line)
  defp plain(line), do: line

  defp look(%{look: %{} = look}, _facts), do: Look.keep(look)

  defp look(%{product_id: id} = line, facts) when is_map_key(facts, id),
    do: facts[id] |> Look.of(line[:variant_id], line[:option_values]) |> Look.keep()

  defp look(_unknown, _facts), do: nil
end
