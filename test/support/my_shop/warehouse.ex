# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.Warehouse do
  @moduledoc "The stock as another system counted it."

  use MishkaCommerce.Plugin.IoSource,
    key: "my_shop.warehouse",
    label: "Our warehouse",
    summary: "The stock as the warehouse counted it last."

  @impl true
  def lists, do: ["stock"]

  @impl true
  def fetch("stock", _site_id), do: {:ok, "csv", ["sku,on_shelf\r\n", "MUG-1,12\r\n"]}
end
