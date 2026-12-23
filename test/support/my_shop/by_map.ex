# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.ByMap do
  @moduledoc "Measures by a list of postcodes, where a real one asks a map."

  use MishkaCommerce.Plugin.Distance,
    key: "my_shop.by_map",
    label: "Distances by map",
    summary: "Looks an address up on a map."

  @far %{"97214" => 2.5, "97230" => 14}

  @impl true
  def distance(%{postcode: postcode}, unit) do
    case @far do
      %{^postcode => miles} -> {:ok, if(unit == :miles, do: miles, else: miles * 1.609)}
      _nowhere_on_it -> :unknown
    end
  end
end
