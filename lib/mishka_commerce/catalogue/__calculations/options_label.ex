# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.OptionsLabel do
  @moduledoc """
  The values of a variant on one line, in the order of the product's options (`MishkaCommerce.Catalogue.Helpers.Options`): what an
  order and its picker call it. `""` for one with none.

  The order is read as the system: who may see a variant is decided by the read of that row, and it has the values already.
  """

  use Ash.Resource.Calculation

  require Ash.Query

  alias MishkaCommerce.Catalogue.Helpers.Options
  alias MishkaCommerce.Catalogue.OptionType

  @impl true
  def load(_query, _opts, _context), do: [:site_id, :product_id, :option_values]

  @impl true
  def calculate(variants, _opts, _context) do
    options =
      variants
      |> Enum.group_by(& &1.site_id, & &1.product_id)
      |> Enum.flat_map(fn {site_id, products} -> options(site_id, Enum.uniq(products)) end)
      |> Enum.group_by(& &1.product_id)

    Enum.map(variants, &(Options.label(&1.option_values, options[&1.product_id] || []) || ""))
  end

  defp options(site_id, products) do
    OptionType
    |> Ash.Query.filter(product_id in ^products)
    |> Ash.Query.select([:product_id, :name, :position])
    |> Ash.read!(tenant: site_id, authorize?: false)
  end
end
