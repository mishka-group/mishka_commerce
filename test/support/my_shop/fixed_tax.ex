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

  alias MishkaCommerce.Pay.TaxAnswer

  @percent 10

  @impl true
  def state(_site_id), do: :on

  @impl true
  def calculate(%{lines: lines, delivery: delivery, in_prices: in_prices} = request) do
    taxed =
      for line <- lines, do: %{reference: line.reference, tax_minor: tax(line.amount, in_prices)}

    delivery = tax(delivery, in_prices)

    TaxAnswer.builder(%{
      site_id: request.site_id,
      currency: request.currency,
      in_prices: in_prices,
      lines: taxed,
      delivery_minor: delivery,
      tax_minor: delivery + Enum.sum_by(taxed, & &1.tax_minor)
    })
  end

  @impl true
  def record(_answer, _reference), do: :ok

  defp tax(nil, _in_prices), do: 0
  defp tax(%{minor: minor}, true), do: div(minor * @percent, 100 + @percent)
  defp tax(%{minor: minor}, false), do: div(minor * @percent, 100)
end
