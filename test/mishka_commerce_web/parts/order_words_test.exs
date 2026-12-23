# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.OrderWordsTest do
  use ExUnit.Case, async: true

  alias MishkaCommerceWeb.Parts.Orders.OrderWords

  defp address(place), do: OrderWords.address(%{ship_to: place})

  test "an address is written as its country writes it, and what is not known is left out" do
    assert ["Maya", "Portland, OR 97214", "United States"] =
             address(%{
               "name" => "Maya",
               "city" => "Portland",
               "region" => "OR",
               "postcode" => "97214",
               "country" => "US"
             })

    assert ["10115 Berlin", "Germany"] =
             address(%{"city" => "Berlin", "postcode" => "10115", "country" => "DE"})

    assert ["Dubai", "United Arab Emirates"] = address(%{"city" => "Dubai", "country" => "AE"})
    assert [] = address(nil)
  end
end
