# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0
defmodule MishkaCommerce.Helpers.CsvTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Helpers.Csv

  test "a cell has the words alone, with none of the marks a page shows them by" do
    marked = "Price is \u2068under\u2069 $30.00"

    assert Csv.text([marked], [[marked, 7, nil]]) ==
             "\uFEFFPrice is under $30.00\r\nPrice is under $30.00,7,\r\n"
  end

  test "a formula is a text, also behind a mark" do
    assert Csv.text(["Name"], [["\u2068=HYPERLINK(1)\u2069"]]) =~ "'=HYPERLINK(1)\r\n"
  end
end
