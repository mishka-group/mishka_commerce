# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.Bought do
  @moduledoc "Writes the lines of an order with it, and the first line of its history: that it was placed, and by whom."

  use Ash.Resource.Change

  alias Ash.Changeset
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
    :option_values,
    :product_data,
    :variant_data,
    :custom,
    :weight_grams,
    :delivered,
    :quantity,
    :unit_minor,
    :discount_minor,
    :tax_minor,
    :total_minor
  ]

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    Changeset.after_action(changeset, fn changeset, order ->
      about = Map.merge(done_by(order, actor), %{at: order.placed_at, facts: facts(changeset)})

      with :ok <- lines(order, Changeset.get_argument(changeset, :lines)),
           {:ok, _event} <- Happened.write(order, :placed, about),
           do: {:ok, order}
    end)
  end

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
  def lines(%{id: id, site_id: site_id, placed_at: at, currency: currency}, lines) do
    lines
    |> Enum.with_index()
    |> Enum.reject(fn {line, _place} -> is_map_key(line, :id) end)
    |> Enum.map(fn {line, place} ->
      line
      |> Map.take(@line)
      |> Map.merge(%{order_id: id, position: place, placed_at: at, currency: currency})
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
end
