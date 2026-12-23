# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.PriceList do
  @moduledoc "Every product with its barcode and price, a line each."

  use MishkaCommerce.Plugin.Feed,
    key: "my_shop.price_list",
    label: "Price list",
    summary: "Every product with its price, a line each.",
    extension: "csv",
    content_type: "text/csv"

  @impl true
  def open(store), do: ["barcode,price ", store.currency, "\n"]

  @impl true
  def entry(%{barcode: nil}), do: {:skip, :no_barcode}
  def entry(%{price: nil}), do: {:skip, :no_price}
  def entry(thing), do: {:ok, [cell(thing.barcode), ",", thing.price, "\n"]}

  defp cell(text), do: [?", String.replace(text, "\"", "\"\""), ?"]
end
