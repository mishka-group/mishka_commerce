# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.FastPost do
  @moduledoc "A courier with a price list of its own, which a real one asks its account for."

  use MishkaCommerce.Plugin.Carrier,
    key: "my_shop.fast_post",
    label: "Fast Post",
    summary: "Parcels in the whole country."

  @impl true
  def state(_site_id), do: :on

  @impl true
  def rates(%{country: "US", weight_grams: grams, currency: currency}) do
    kilos = ceil(grams / 1_000)

    {:ok,
     [
       offer("ground", "Fast Post Ground", "2 to 4 days", 500 + 100 * kilos, currency),
       offer("air", "Fast Post Air", "1 day", 1_500 + 300 * kilos, currency)
     ]}
  end

  def rates(_elsewhere), do: {:ok, []}

  defp offer(service, name, takes, minor, currency),
    do: %{service: service, name: name, takes: takes, price_minor: minor, currency: currency}
end
