# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.SetPrice do
  @moduledoc """
  The price of a set that follows its parts (`set_price_way: :parts`): the sum of each part's price times
  its units, less `set_percent_off`, rounded to the currency's smallest unit. It moves with a part's
  price, in the same transaction.

  A part with no price yet leaves the set's price as it is. A price before (`compare_at_minor`) that is
  no higher than the new one is taken off.
  """

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Bundle, Product}

  @doc """
  Prices `product` again when it is such a set, and every such set with one of the `repriced` variants
  in it. Answers the ids of those other sets whose price moved, their `version` counted up.

  It runs as the system: a person who may set a price moves the sets that follow it, whatever they are.
  """
  @spec follow(struct(), [String.t()], struct() | nil) :: {:ok, [String.t()]} | {:error, term()}
  def follow(%{id: id, site_id: site_id} = product, repriced, actor) do
    sets = own(product) ++ with_parts(repriced, site_id)

    sets
    |> Enum.uniq()
    |> read(site_id)
    |> Enum.reduce_while({:ok, []}, fn set, {:ok, moved} ->
      case price(set, actor) do
        :same -> {:cont, {:ok, moved}}
        {:ok, _variant} when set.id == id -> {:cont, {:ok, moved}}
        {:ok, _variant} -> {:cont, touched(set, moved)}
        {:error, error} -> {:halt, {:error, error}}
      end
    end)
  end

  defp own(%{set_price_way: :parts, id: id}), do: [id]
  defp own(_product), do: []

  defp with_parts([], _site_id), do: []

  defp with_parts(variant_ids, site_id) do
    Bundle
    |> Ash.Query.filter(part_variant_id in ^variant_ids and product.set_price_way == :parts)
    |> Ash.Query.select([:product_id])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(& &1.product_id)
  end

  defp read([], _site_id), do: []

  defp read(ids, site_id) do
    Product
    |> Ash.Query.filter(id in ^ids)
    |> Ash.Query.load([:variants, parts: [:part_variant]])
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp price(%{parts: [_ | _] = parts, variants: [variant], set_percent_off: off}, actor) do
    prices = Enum.map(parts, &{&1.part_variant.price_minor, &1.quantity})

    case Enum.all?(prices, fn {price, _units} -> is_integer(price) end) do
      true -> moved(variant, sum(prices, off), actor)
      false -> :same
    end
  end

  defp price(_no_set, _actor), do: :same

  # Rounded half up, as `MishkaCommerce.Money.percent/2` does. Whole numbers need no currency.
  defp sum(prices, off) do
    sum = Enum.sum_by(prices, fn {price, units} -> price * units end)
    max(1, div(sum * (100 - off) + 50, 100))
  end

  defp moved(%{price_minor: price}, price, _actor), do: :same

  defp moved(variant, price, actor) do
    before = variant.compare_at_minor

    Ash.update(
      variant,
      %{price_minor: price, compare_at_minor: if(before && before > price, do: before)},
      action: :system_follow_parts,
      tenant: variant.site_id,
      actor: actor,
      authorize?: false
    )
  end

  defp touched(set, moved) do
    touch!(set)
    {:ok, [set.id | moved]}
  end

  @doc "Counts the version of a product up, so an editor that has it open is told (`:system_touch`)."
  @spec touch!(struct()) :: struct()
  def touch!(product),
    do:
      Ash.update!(product, %{}, action: :system_touch, tenant: product.site_id, authorize?: false)
end
