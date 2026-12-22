# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.BankRates do
  @moduledoc "The euro's rates of the day, from what a job of its own fetched last."

  use MishkaCommerce.Plugin.Market,
    key: "my_shop.bank_rates",
    label: "Rates of the central bank",
    summary: "Takes the rates of the day from the bank."

  @kept %{"USD" => "1.0842", "GBP" => "0.8415"}

  @impl true
  def rates("EUR", _site_id) do
    Map.new(@kept, fn {code, rate} ->
      {code, %{rate: Decimal.new(rate), at: ~U[2026-12-22 15:00:00Z]}}
    end)
  end

  def rates(_base, _site_id), do: %{}
end
