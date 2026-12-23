# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.FixedTax do
  @moduledoc "One rate for every order, for a shop that sells in one place alone."

  use MishkaCommerce.Plugin.TaxService,
    key: "my_shop.fixed_tax",
    label: "Fixed tax",
    summary: "Ten percent on every order.",
    on_by_default: false,
    priority: 10

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Pay.TaxAnswer

  @percent 10

  @impl true
  def state(_site_id), do: :on

  @impl true
  def calculate(%{lines: lines, delivery: delivery, in_prices: in_prices} = request) do
    taxed =
      for line <- lines, do: %{reference: line.reference, tax: tax(line.amount, in_prices)}

    delivery = if delivery, do: tax(delivery, in_prices)
    parts = Enum.reject([delivery | Enum.map(taxed, & &1.tax)], &is_nil/1)

    TaxAnswer.builder(%{
      site_id: request.site_id,
      currency: request.currency,
      in_prices: in_prices,
      lines: taxed,
      delivery: delivery,
      tax: Amount.total(parts, request.currency)
    })
  end

  @impl true
  def record(_answer, _reference), do: :ok

  defp tax(amount, false), do: Amount.percent(amount, @percent)

  defp tax(amount, true),
    do: amount |> Money.mult!(@percent) |> Money.div!(100 + @percent) |> Amount.round()
end
