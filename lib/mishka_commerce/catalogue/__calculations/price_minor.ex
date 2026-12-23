# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.PriceMinor do
  @moduledoc """
  The price of a variant as a whole number of its currency's smallest unit, for the code that has not moved to
  `MishkaCommerce.Amount` yet: the orders. It goes with `MishkaCommerce.Money`.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Money, as: Old

  @impl true
  def load(_query, _opts, _context), do: [:price]

  @impl true
  def calculate(variants, _opts, _context),
    do: Enum.map(variants, &(&1.price && Old.from_pay(&1.price).minor))
end
