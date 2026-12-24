# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.FilesTest do
  @moduledoc "The files Commerce writes and reads by itself: what a cell keeps, how a file may be cut, and what is wrong with one."
  use ExUnit.Case, async: true

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Csv, as: Text
  alias MishkaCommerce.Io.Formats.{Csv, Json}

  @hard [
    "=1+1",
    "+44 20",
    "-5",
    "@name",
    "'=1",
    "''=1",
    "'plain",
    "a, b; c",
    ~s(she said "yes"),
    "two\nlines",
    "\ttab",
    "سلام",
    "",
    " spaces ",
    "\\ back \\\" slash {[",
    "2026-12-24"
  ]

  for format <- [Csv, Json] do
    test "#{inspect(format)} gives every cell back as it was, however the file is cut" do
      file = written(unquote(format), ["a", "b"], Enum.map(@hard, &[&1, "x"]))
      whole = read(unquote(format), [file])
      assert Enum.map(whole, fn {_line, row} -> row["a"] end) == @hard

      for size <- [1, 2, 3, 7, 64], do: assert(read(unquote(format), cut(file, size)) == whole)
    end
  end

  test "no cell of a CSV starts as a formula does, and a number stays a number" do
    file = written(Csv, ["a"], Enum.map(@hard, &[&1]) ++ [[-5]])
    assert file =~ "'=1+1"
    assert file =~ "\n-5\r\n"

    assert [_names | rows] = [file] |> Text.rows(1_000) |> Enum.to_list()
    assert Enum.map(rows, fn {_line, [cell]} -> cell end) == @hard ++ ["-5"]
    refute file =~ ~r/^"?[=+@]/m
  end

  test "a spreadsheet of another country is read: a semicolon, a tab, a line that says which, and any end of line" do
    for text <- ["sku;price\r\nA;1,50\r\n", "sku\tprice\nA\t1,50", "sep=;\r\nsku;price\rA;1,50\r"],
        do: assert(read(Csv, [text]) == [{2, %{"sku" => "A", "price" => "1,50"}}])
  end

  test "a line has the number the spreadsheet shows, an empty one is passed over" do
    assert [{2, %{"a" => "1\n2"}}, {4, %{"a" => "3"}}] = read(Csv, ["a,b\n\"1\n2\",\n,\n3\n"])
  end

  test "what is wrong with a CSV is said in words" do
    assert [{2, {:wrong, "This line has more cells" <> _rest}}, {3, %{"a" => "1"}}] =
             read(Csv, ["a\n1,2\n1\n"])

    assert [{1, {:stop, "The column “a” is there twice" <> _rest}}] = read(Csv, ["a,a\n1,2\n"])

    assert [{1, {:stop, "The file is not saved as UTF-8" <> _rest}}] =
             read(Csv, [<<"pre", 0xE9, "cio,b\n1,2\n">>])

    assert [{2, %{}}, {3, {:stop, "A quote opens at line" <> _rest}}] =
             read(Csv, ["a\n1\n\"2\n3\n4\n"])
  end

  test "a JSON somebody else wrote is read, and what is no list is not" do
    text = ~s( [ {"a": 1.5, "b": true, "c": null, "d": {"x": ["}"]}} ,\n {"a":"\\"]"} ] )

    assert read(Json, cut(text, 5)) == [
             {1, %{"a" => "1.5", "b" => "yes", "c" => "", "d" => ~s({"x":["}"]})}},
             {2, %{"a" => "\"]"}}
           ]

    for wrong <- [~s({"a":1}), ~s([1,2]), ~s([{"a":1}), "", "<html>"] do
      assert {_line, {:stop, "The file is not a JSON list" <> _rest}} =
               Json |> read([wrong]) |> List.last()
    end

    assert [{1, {:stop, "Row" <> _rest}}] = read(Json, [~s([{"a" 1}])])
  end

  defp written(format, columns, rows) do
    lines = for {row, index} <- Enum.with_index(rows), do: format.row(columns, row, index)
    close = if function_exported?(format, :close, 1), do: format.close(columns), else: ""
    IO.iodata_to_binary([format.open(columns), lines, close])
  end

  defp read(format, pieces) do
    for {line, found} <- format.read(pieces) do
      case found do
        {why, sentence} -> {line, {why, Localized.unmark(sentence)}}
        cells -> {line, cells}
      end
    end
  end

  defp cut(text, size) when byte_size(text) <= size, do: [text]

  defp cut(text, size) do
    <<piece::binary-size(^size), rest::binary>> = text
    [piece | cut(rest, size)]
  end
end
