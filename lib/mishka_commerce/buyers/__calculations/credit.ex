# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Calculations.Credit do
  @moduledoc "The store credit a customer has: what their lines add up to, in the currency of the last."

  use Ash.Resource.Calculation

  alias MishkaCommerce.Amount

  @impl true
  def load(_query, _opts, _context), do: [:credit_worth, :credit_currency]

  @impl true
  def calculate(customers, _opts, _context), do: Enum.map(customers, &credit/1)

  defp credit(%{credit_worth: nil}), do: nil
  defp credit(%{credit_worth: worth, credit_currency: currency}), do: Amount.of(currency, worth)
end
