# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Calculations.WeightUnit do
  @moduledoc "In which unit the store of a row writes a weight, `:metric` or `:imperial`, read once for all rows."

  use Ash.Resource.Calculation

  alias MishkaCommerce.Catalogue.Helpers.Stores

  @impl true
  def load(_query, _opts, _context), do: [:site_id]

  @impl true
  def calculate(rows, _opts, _context) do
    stores = rows |> Enum.map(& &1.site_id) |> Stores.facts()
    Enum.map(rows, &((stores[&1.site_id] || %{})[:weight_unit] || :metric))
  end
end
