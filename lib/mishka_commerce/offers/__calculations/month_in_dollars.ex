# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Calculations.MonthInDollars do
  @moduledoc """
  What a discount brought and gave away in the last 30 days, in US cents at its store's rate of today, for the list of
  a master, where stores with different currencies stand together: `%{sales: 5_020, given: 480}`.

  `:no_rate` when the store has no rate to the US dollar (`MishkaCommerce.Store.Helpers.Rates`). The rates are read once
  for each store in the list, and not at all for one that sells in dollars.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Money
  alias MishkaCommerce.Store.Helpers.Rates

  @shared "USD"

  @typedoc "Both amounts in US cents, or that there is no rate to them."
  @type t :: %{sales: integer(), given: integer()} | :no_rate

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

  defp dollars(minor, @shared, _rates), do: {:ok, minor}

  defp dollars(minor, currency, %Rates{base: currency} = rates) do
    with {:ok, money} <- Money.new(minor, currency),
         {:ok, dollars} <- Rates.convert(rates, Money.now(money), @shared) do
      {:ok, Money.from_pay(dollars).minor}
    else
      _no_rate -> :error
    end
  end

  defp dollars(_minor, _currency, _no_rates), do: :error
end
