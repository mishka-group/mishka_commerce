# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.Look do
  @moduledoc """
  The `look` of each row of a list (`MishkaCommerce.Catalogue.Look`), worked out for all of them at once. `of: :product` is a
  product, and `of: :variant` a variant, or a shelf of the stock, which is the same row.

  What it is worked out of is read as the system (`MishkaCommerce.Catalogue.Looks`): who may see a product or a variant is
  decided by the read of that row, and a look tells nothing a page would not draw.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Catalogue.{Look, Looks}

  @impl true
  def load(_query, [of: :product], _context), do: [:site_id, :kind, :icon, :color]
  def load(_query, [of: :variant], _context), do: [:site_id, :product_id, :option_values]

  @impl true
  def calculate(rows, opts, _context) do
    facts =
      rows
      |> Enum.group_by(& &1.site_id)
      |> Enum.reduce(%{}, fn {site_id, rows}, facts ->
        Map.merge(facts, facts(opts[:of], rows, site_id))
      end)

    Enum.map(rows, &look(opts[:of], &1, facts))
  end

  defp facts(:product, products, site_id), do: Looks.of_products(products, site_id)

  defp facts(:variant, variants, site_id),
    do: variants |> Enum.map(& &1.product_id) |> Looks.facts(site_id)

  defp look(:product, %{id: id}, facts), do: Look.of(facts[id])

  defp look(:variant, %{id: id, product_id: product_id, option_values: values}, facts),
    do: Look.of(facts[product_id], id, values)
end
