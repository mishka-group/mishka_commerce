# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.OfProduct do
  @moduledoc "What a line of the products list says (`listed`), for a row that is a product under another name."

  use Ash.Resource.Calculation

  @impl true
  def load(_query, _opts, _context), do: [product: [:listed]]

  @impl true
  def calculate(rows, _opts, _context), do: Enum.map(rows, & &1.product.listed)
end
