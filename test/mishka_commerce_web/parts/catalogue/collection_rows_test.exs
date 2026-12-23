# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.CollectionRowsTest do
  use ExUnit.Case, async: true

  alias MishkaCommerceWeb.Parts.Catalogue.CollectionRows

  defp stock(units, shelves, status \\ :live) do
    listed = %{
      name: "Mug",
      line: nil,
      look: nil,
      variants: length(shelves),
      units: units,
      shelves: shelves,
      from: nil,
      to: nil
    }

    CollectionRows.entry(%{id: "mug", status: status, listed: listed}, %{}).stock_tone
  end

  test "the stock of a product has the colour of what its variants have left" do
    assert stock(17, [:in_stock, :in_stock]) == :ok
    assert stock(3, [:in_stock, :low]) == :warn
    assert stock(9, [:in_stock, :sold_out]) == :warn
    assert stock(0, [:sold_out, :sold_out]) == :bad
    assert stock(nil, []) == :mute
    assert stock(17, [:in_stock], :draft) == :mute
  end
end
