# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.ToSell do
  @moduledoc """
  How many units of a variant can be sold. A set has no stock of its own: it sells the smallest of each
  part's units divided by how many are in the set, and `held_back_by` is the part that sets it.

      ToSell.of([mug.id, gift_box.id], site_id)
      #=> %{mug.id => %{units: 34, held_back_by: nil}, gift_box.id => %{units: 6, held_back_by: whisk.id}}

  `units: nil` is a variant nobody counts, which is never sold out. The stock of what is no set comes from
  `counted`, a function of ids and the store, in one query for all of them. Until the stock area is
  there (lane 3.4) its default counts nothing.

  It reads as the system: a cart asks for a visitor, and is told numbers of variants it named.
  """

  require Ash.Query

  alias MishkaCommerce.Catalogue.Variant

  @typedoc "What can be sold of one variant."
  @type t :: %{units: non_neg_integer() | nil, held_back_by: String.t() | nil}

  @typedoc "The units to sell of each variant that is counted."
  @type counted :: ([String.t()], String.t() -> %{String.t() => integer()})

  @doc "What can be sold of each of the variants, with a fixed number of queries whatever their number."
  @spec of([String.t()], String.t(), counted()) :: %{String.t() => t()}
  def of(variant_ids, site_id, counted \\ &nobody_counts/2) do
    variants = read(variant_ids, site_id)
    leaves = variants |> Enum.flat_map(&leaves/1) |> Enum.uniq()
    units = counted.(leaves, site_id)

    Map.new(variants, &{&1.id, to_sell(&1, units)})
  end

  defp nobody_counts(_variant_ids, _site_id), do: %{}

  defp read(ids, site_id) do
    Variant
    |> Ash.Query.filter(id in ^ids)
    |> Ash.Query.select([:id, :product_id])
    |> Ash.Query.load(product: [parts: [part_variant: [:product]]])
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp leaves(%{product: %{parts: []}, id: id}), do: [id]
  defp leaves(%{product: %{parts: parts}}), do: Enum.map(parts, & &1.part_variant_id)

  defp to_sell(%{product: %{parts: []} = product, id: id}, units),
    do: %{units: counted(product, units[id]), held_back_by: nil}

  defp to_sell(%{product: %{parts: parts}}, units) do
    parts
    |> Enum.map(fn %{part_variant_id: id, part_variant: %{product: product}, quantity: quantity} ->
      {whole(counted(product, units[id]), quantity), id}
    end)
    |> Enum.reject(&is_nil(elem(&1, 0)))
    |> Enum.min(fn -> {nil, nil} end)
    |> then(fn {units, part} -> %{units: units, held_back_by: part} end)
  end

  defp counted(%{count_stock: false}, _units), do: nil
  defp counted(_product, nil), do: nil
  defp counted(_product, units), do: max(units, 0)

  defp whole(nil, _quantity), do: nil
  defp whole(units, quantity), do: div(units, quantity)
end
