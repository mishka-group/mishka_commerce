# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.Csv do
  @moduledoc """
  Rows as the text of a CSV file (RFC 4180), in UTF-8 with the mark a spreadsheet knows it by. A cell a spreadsheet would run as a
  formula is written with an apostrophe before it, so a name such as `=HYPERLINK(...)` stays a text. The marks that show a word in the
  other direction on a page (`MishkaCmsCore.Localized.unmark/1`) are characters in a file, so they are left out. An amount is given as
  `MishkaCommerce.Amount.plain/1`, with its currency in a column of its own.
  """

  alias MishkaCmsCore.Localized

  @mark "\uFEFF"
  @formula ["=", "+", "-", "@", "\t", "\r"]

  @doc "The file: `heads` on the first line, then a line for each row."
  @spec text([String.t()], Enumerable.t()) :: String.t()
  def text(heads, rows) do
    [heads]
    |> Stream.concat(rows)
    |> Enum.map(&[&1 |> Enum.map(fn cell -> cell(cell) end) |> Enum.intersperse(","), "\r\n"])
    |> then(&IO.iodata_to_binary([@mark, &1]))
  end

  defp cell(nil), do: ""

  defp cell(value) when is_binary(value),
    do: value |> Localized.unmark() |> harmless() |> quoted()

  defp cell(value), do: value |> to_string() |> quoted()

  defp harmless(text), do: if(String.starts_with?(text, @formula), do: "'" <> text, else: text)

  defp quoted(text) do
    if String.contains?(text, [",", "\"", "\n", "\r"]),
      do: ["\"", String.replace(text, "\"", "\"\""), "\""],
      else: text
  end

  @doc "`text` as a part of a file's name: small letters, digits and dashes."
  @spec name(String.t()) :: String.t()
  def name(text) do
    text |> String.downcase() |> String.replace(~r/[^\p{L}\p{N}]+/u, "-") |> String.trim("-")
  end
end
