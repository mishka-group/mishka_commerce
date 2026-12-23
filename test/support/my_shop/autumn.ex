# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.Autumn do
  @moduledoc "Gives the products of the shop the colours of the season."

  use MishkaCommerce.Plugin.Palette,
    key: "my_shop.autumn",
    label: "Autumn colours",
    summary: "Gives the products of the store the colours of the season."

  @impl true
  def colors(_site_id), do: ["#c98a6b", "#8f6b4a", "#d8c49a"]
end
