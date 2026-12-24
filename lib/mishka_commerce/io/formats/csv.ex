# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Formats.Csv do
  @moduledoc """
  A CSV file (RFC 4180), which every spreadsheet opens and saves. It is written in UTF-8 with the mark a spreadsheet knows it by, and
  read with a comma, a semicolon or a tab between the cells, whichever its first line has, since a spreadsheet of another country
  writes another one.

  A text that a spreadsheet would run as a formula is written with an apostrophe before it, and read without it
  (`MishkaCommerce.Helpers.Csv`). A line's number is the one the spreadsheet shows: the names of the columns are line 1.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.IoFormat,
    key: "csv",
    label: gettext_noop("CSV, for a spreadsheet"),
    summary: gettext_noop("A line for each row. Every spreadsheet opens it."),
    extension: "csv",
    content_type: "text/csv; charset=utf-8",
    priority: 10,
    always_on: true

  alias MishkaCommerce.Helpers.Csv

  @longest 2_000_000

  @impl true
  def open(columns), do: [Csv.mark(), Csv.line(columns)]

  @impl true
  def row(_columns, cells, _index), do: Csv.line(cells)

  @impl true
  def read(pieces) do
    pieces
    |> Csv.rows(@longest)
    |> Stream.transform(nil, &named/2)
  end

  defp named({line, {:stop, why}}, _heads), do: {[{line, {:stop, stopped(why, line)}}], :over}
  defp named(_row, :over), do: {:halt, :over}

  defp named({line, cells}, nil) do
    heads = cells |> Enum.map(&String.trim/1) |> without_empty_end()

    case heads -- Enum.uniq(heads) do
      [] ->
        {[], heads}

      [twice | _more] ->
        sentence =
          gettext("The column “{$name}” is there twice. Take one of them out.", name: twice)

        {[{line, {:stop, sentence}}], :over}
    end
  end

  defp named({line, cells}, heads) do
    if Enum.all?(cells, &(&1 == "")),
      do: {[], heads},
      else: {[{line, row_of(heads, cells)}], heads}
  end

  defp row_of(heads, cells) do
    {here, beyond} = Enum.split(cells, length(heads))

    if Enum.all?(beyond, &(&1 == "")),
      do: heads |> Enum.zip(Stream.concat(here, Stream.cycle([""]))) |> Map.new(),
      else: {:wrong, gettext("This line has more cells than the first line has columns.")}
  end

  defp without_empty_end(heads),
    do: heads |> Enum.reverse() |> Enum.drop_while(&(&1 == "")) |> Enum.reverse()

  defp stopped(:encoding, _line) do
    gettext(
      "The file is not saved as UTF-8, so its letters cannot be read. In your spreadsheet choose “CSV UTF-8” as you save it."
    )
  end

  defp stopped(:quote, line) do
    gettext("A quote opens at line {$line} and never closes, so what follows cannot be read.",
      line: line
    )
  end
end
