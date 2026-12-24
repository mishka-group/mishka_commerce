# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Units do
  @moduledoc """
  What the lines of a cart or an order take off the shelf. A line is `%{variant_id:, quantity:}`; a set
  takes its parts, each as many times as it is in the set; the same variant on two lines is counted once,
  together. What nobody counts, by the product's `count_stock` or by its kind
  (`MishkaCommerce.Catalogue.Kinds.tracks_stock?/1`), takes nothing and is left out.
  """

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Kinds, Variant}
  alias MishkaCommerce.Plugin.ProductKind.Sold

  @typedoc "A line of a cart or an order. Other keys are left alone."
  @type line :: %{
          required(:variant_id) => String.t(),
          required(:quantity) => pos_integer(),
          optional(atom()) => term()
        }

  @typedoc "What is wanted of one variant, and how many of it may be sold before they arrive."
  @type wanted :: %{units: pos_integer(), ahead: :no | :any | pos_integer()}

  @doc """
  The units the lines take of each variant, by its id, in two queries whatever the number of lines.
  A variant the store does not have raises: the caller read the lines from its own rows.
  """
  @spec of([line()], String.t()) :: %{String.t() => wanted()}
  def of([], _site_id), do: %{}

  def of(lines, site_id), do: lines |> by_line(site_id) |> together()

  @doc "What `by_line/2` answers, each variant once for all lines."
  @spec together([[{String.t(), wanted()}]]) :: %{String.t() => wanted()}
  def together(each) do
    for one <- each, {id, wanted} <- one, reduce: %{} do
      all ->
        Map.update(all, id, wanted, fn seen ->
          %{
            units: seen.units + wanted.units,
            ahead: stricter(seen.ahead, wanted.ahead)
          }
        end)
    end
  end

  @doc "The same for each line alone, `[{variant_id, wanted}]` in the order of the lines."
  @spec by_line([line()], String.t()) :: [[{String.t(), wanted()}]]
  def by_line([], _site_id), do: []

  def by_line(lines, site_id) do
    ids = lines |> Enum.map(& &1.variant_id) |> Enum.uniq()
    variants = read!(ids, site_id)

    for line <- lines do
      for {variant, each} <- leaves(variants[line.variant_id]), counted?(variant) do
        units = each * positive!(line.quantity)
        {variant.id, %{units: units, ahead: ahead(variants[line.variant_id].product, each)}}
      end
    end
  end

  defp positive!(quantity) when is_integer(quantity) and quantity > 0, do: quantity

  defp read!(ids, site_id) do
    variants =
      Variant
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.load(product: [parts: [part_variant: [:product]]])
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Map.new(&{&1.id, &1})

    case ids -- Map.keys(variants) do
      [] -> variants
      gone -> raise ArgumentError, "no variant #{Enum.join(gone, ", ")} in the store #{site_id}"
    end
  end

  defp leaves(%{product: %{parts: []}} = variant), do: [{variant, 1}]
  defp leaves(%{product: %{parts: parts}}), do: Enum.map(parts, &{&1.part_variant, &1.quantity})

  defp counted?(%{product: %{count_stock: false}}), do: false
  defp counted?(%{product: product} = variant), do: Kinds.tracks_stock?(Sold.of(product, variant))

  # The product that is bought says whether it may be sold ahead: a set does so for its parts.
  defp ahead(%{sold_out_way: :pre_order, pre_order_cap: nil}, _each), do: :any
  defp ahead(%{sold_out_way: :pre_order, pre_order_cap: cap}, each), do: cap * each
  defp ahead(_product, _each), do: :no

  defp stricter(:no, _other), do: :no
  defp stricter(_other, :no), do: :no
  defp stricter(:any, other), do: other
  defp stricter(other, :any), do: other
  defp stricter(one, two), do: min(one, two)
end
