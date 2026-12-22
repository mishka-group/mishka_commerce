# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.PostcodesTest do
  use ExUnit.Case, async: true

  alias MishkaCommerceWeb.FieldTypes.Postcodes

  test "what was typed goes on as it is, and nothing is no postcode" do
    assert Postcodes.parse_params("97201, 97202", %{}) == ["97201, 97202"]
    assert Postcodes.parse_params(["97201", "97202"], %{}) == ["97201", "97202"]

    for nothing <- ["", "  ", nil, %{}, [1]],
        do: assert(Postcodes.parse_params(nothing, %{}) == [])
  end
end
