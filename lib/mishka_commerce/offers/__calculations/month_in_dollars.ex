# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Calculations.MonthInDollars do
  @moduledoc """
  What a discount brought and gave away in the last 30 days, in US dollars at its store's rate of today, for the list of
  a master, where stores with different currencies stand together: `%{sales: Money.new(:USD, "50.20"), given: Money.new(:USD, "4.80")}`.

  `:no_rate` when the store has no rate to the US dollar (`MishkaCommerce.Store.Helpers.Rates`). The rates are read once
  for each store in the list, and not at all for one that sells in dollars.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Store.Helpers.Rates

  @shared "USD"

  @typedoc "Both amounts in US dollars, or that there is no rate to them."
  @type t :: %{sales: Money.t(), given: Money.t()} | :no_rate

  @impl true
  def load(_query, _opts, _context), do: [:site_id, :currency, :month_sales, :month_given]

  @impl true
  def calculate(discounts, _opts, _context) do
    rates =
      discounts
      |> Enum.reject(&(&1.currency == @shared))
      |> Enum.map(& &1.site_id)
      |> Enum.uniq()
      |> Map.new(&{&1, Rates.of(&1)})

    Enum.map(discounts, &shown(&1, rates[&1.site_id]))
  end

  defp shown(%{month_sales: sales, month_given: given, currency: currency}, rates) do
    with {:ok, sales} <- dollars(sales, currency, rates),
         {:ok, given} <- dollars(given, currency, rates) do
      %{sales: sales, given: given}
    else
      :error -> :no_rate
    end
  end

  defp dollars(amount, @shared, _rates), do: {:ok, amount || Amount.of(@shared, 0)}

  defp dollars(amount, currency, %Rates{base: currency} = rates) do
    case Rates.convert(rates, amount || Amount.of(currency, 0), @shared) do
      {:ok, dollars} -> {:ok, dollars}
      _no_rate -> :error
    end
  end

  defp dollars(_amount, _currency, _no_rates), do: :error
end
